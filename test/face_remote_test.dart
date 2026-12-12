import 'package:flutter_test/flutter_test.dart';
import 'package:ovos_gui_visage/face/composed_theme.dart';
import 'package:ovos_gui_visage/face/face.dart';
import 'package:ovos_gui_visage/face/face_palette.dart';
import 'package:ovos_gui_visage/face/face_remote.dart';
import 'package:ovos_gui_visage/face/face_spec.dart';
import 'package:ovos_gui_visage/face/styles/line_mouths.dart';
import 'package:ovos_gui_visage/face/styles/shape_eyes.dart';

import 'faults.dart';
import 'recorded_answers.dart';
import 'recording_bus.dart';

void main() {
  late RecordingBus bus;
  late FaceController controller;
  late List<FaceSpec> saved;
  late FaceRemote remote;
  late int pickers;

  setUp(() {
    bus = RecordingBus();
    controller = FaceController();
    saved = [];
    pickers = 0;
    remote = FaceRemote(
      bus,
      controller,
      initial: FaceSpec.parse('visage'),
      persist: (spec) async => saved.add(spec),
      picker: () async => pickers++,
    );
  });

  test('set changes the parts named, repaints the controller, saves and announces', () {
    bus.send(faceSetMessage, {'eyes': 'block', 'mouthSize': 'large'});
    expect(remote.spec, const FaceSpec(eyes: 'block', mouthSize: 'large'));
    final theme = controller.theme as ComposedTheme;
    expect(theme.eyeStyle, isA<BlockEyes>());
    expect(theme.mouthScale, 1.4);
    expect(saved, [const FaceSpec(eyes: 'block', mouthSize: 'large')]);
    expect(bus.types, [faceStateMessage]);
    expect(bus.data(0)!['eyes'], 'block');
    expect(bus.data(0)!['preset'], isNull);
  });

  test('a preset in the payload resets the pairing and keeps the size', () {
    bus.send(faceSetMessage, {'mouthSize': 'large'});
    bus.send(faceSetMessage, {'preset': 'retro'});
    expect(remote.spec, const FaceSpec(eyes: 'ring', mouth: 'waveform', mouthSize: 'large'));
    expect((controller.theme as ComposedTheme).mouthStyle, isA<WaveformMouth>());
    expect(bus.data(1)!['preset'], 'retro');
  });

  test('get answers with the state and what is available', () {
    bus.send(faceGetMessage);
    final state = bus.data(0)!;
    expect(state['eyes'], 'lens');
    expect(state['preset'], 'visage');
    expect((state['available'] as Map)['eyes'], contains('aperture'));
    expect((state['available'] as Map)['preset'], contains('mark1'));
    expect((state['available'] as Map)['colours'], ['visage', 'ember', 'mint', 'rose', 'ice', 'mark1']);
    expect(state['colours'], 'visage');
  });

  test('set with a colourway name repaints in it, saves it and announces it', () {
    bus.send(faceSetMessage, {'colours': 'ember'});
    expect(remote.spec.colours, FacePalette.ember);
    expect(controller.theme.palette, FacePalette.ember);
    expect(saved.single.colours, FacePalette.ember);
    expect(bus.data(0)!['colours'], 'ember');
    expect(bus.data(0)!['preset'], 'visage');
  });

  test('set with a colours object announces the tokens', () {
    bus.send(faceSetMessage, {
      'colours': {'eye': '#FFB547', 'accent': '#3FD3C6'},
    });
    expect(controller.theme.palette.accent, FacePalette.parse({'accent': '#3FD3C6'}).accent);
    final colours = bus.data(0)!['colours'] as Map;
    expect(colours['eye'], '#FFB547');
    expect(colours['mouth'], '#FFFFFF');
  });

  test('get and set are also answered to the asker, the usual OVOS way', () {
    bus.send(faceGetMessage, null, {'source': 'panel', 'destination': 'visage', 'session': 'x'});
    bus.send(faceSetMessage, {'preset': 'mark1'}, {'source': 'panel'});
    expect([for (final a in bus.answers) a[0]], ['visage.face.get.response', 'visage.face.set.response']);
    expect((bus.answers[0][1] as Map)['preset'], 'visage');
    expect(bus.answers[0][2], {'destination': 'panel', 'session': 'x'});
    expect((bus.answers[1][1] as Map)['preset'], 'mark1');
    expect(bus.answers[1][2], {'destination': 'panel'});
    expect(bus.types, [faceStateMessage, faceStateMessage]);
  });

  test('a payload that is not an object is reported and ignored', () async {
    final faults = await collectFaults(() async => bus.handlers[faceSetMessage]!({'type': faceSetMessage, 'data': 'mark1'}));
    expect(faults, hasLength(1));
    expect(remote.spec, FaceSpec.visage);
    expect(saved, isEmpty);
  });

  test('a save that fails is reported, and the face still changed', () async {
    final failing = FaceRemote(
      RecordingBus(),
      controller,
      initial: FaceSpec.visage,
      persist: (_) async => throw StateError('disk full'),
    );
    final faults = await collectFaults(() async {
      failing.apply(FaceSpec.parse('pod'));
      await Future<void>.delayed(Duration.zero);
    });
    expect(faults, hasLength(1));
    expect(failing.spec.presetName, 'pod');
  });

  test('picker opens the picker page and changes nothing', () {
    bus.send(facePickerMessage);
    expect(pickers, 1);
    expect(bus.types, isEmpty);
    expect(saved, isEmpty);
  });

  test('picker on a display without one, or a picker that fails, is reported', () async {
    final none = RecordingBus();
    FaceRemote(none, controller, initial: FaceSpec.visage, persist: (_) async {});
    final failing = RecordingBus();
    FaceRemote(failing, controller, initial: FaceSpec.visage, persist: (_) async {}, picker: () async => throw StateError('no'));
    final faults = await collectFaults(() async {
      none.send(facePickerMessage);
      failing.send(facePickerMessage);
      await Future<void>.delayed(Duration.zero);
    });
    expect([for (final f in faults) f.exception.runtimeType], [StateError, StateError]);
    expect('${faults.last.exception}', contains('no'));
  });

  test('the answers match the ones recorded from a live bus', () {
    expectRecordedAnswers(bus, recordedAnswers('face_answers'));
  });

  test('expression shows on the face for a moment, and changes nothing else', () {
    bus.send(faceExpressionMessage, {'name': 'surprised'});
    expect(controller.wide, isTrue);
    bus.send(faceExpressionMessage, {'name': 'sleepy', 'seconds': 3});
    expect(controller.drowsy, isTrue);
    expect(controller.targetEyeLid, greaterThan(0.4));
    bus.send(faceExpressionMessage, {'name': 'blink'});
    expect(controller.blinking, isTrue);
    expect(bus.types, isEmpty);
    expect(saved, isEmpty);
  });

  test('an expression goes back by itself', () async {
    bus.send(faceExpressionMessage, {'name': 'surprised', 'seconds': 0.05});
    expect(controller.wide, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(controller.wide, isFalse);
  });

  test('an expression it does not know is reported and ignored', () async {
    final faults = await collectFaults(() async {
      bus.handlers[faceExpressionMessage]!({
        'type': faceExpressionMessage,
        'data': {'name': 'wink'},
      });
      bus.handlers[faceExpressionMessage]!({'type': faceExpressionMessage, 'data': 'surprised'});
    });
    expect(faults, hasLength(2));
    expect(controller.wide, isFalse);
  });

  test('an earlier, shorter request no longer ends a newer one early', () async {
    bus.send(faceExpressionMessage, {'name': 'surprised', 'seconds': 0.05});
    bus.send(faceExpressionMessage, {'name': 'surprised', 'seconds': 0.3});
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(controller.wide, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(controller.wide, isFalse);
  });

  test('the newest request on a flag replaces the one before: surprised for 10 s, then a listen start', () async {
    bus.send(faceExpressionMessage, {'name': 'surprised', 'seconds': 10});
    controller.widen();
    expect(controller.wide, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(controller.wide, isFalse);
  });

  test('state names the expressions', () {
    bus.send(faceGetMessage);
    expect((bus.data(0)!['available'] as Map)['expression'], ['blink', 'surprised', 'sleepy']);
  });

  test('sleepy lowers the upper lid and leaves the eye open; it goes back by itself', () async {
    bus.send(faceExpressionMessage, {'name': 'sleepy', 'seconds': 0.05});
    expect(controller.targetEyeLid, greaterThan(0.4));
    expect(controller.targetEyeOpen, 1);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(controller.targetEyeLid, 0);
  });
}
