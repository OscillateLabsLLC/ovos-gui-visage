import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovos_gui_visage/attention.dart';
import 'package:ovos_gui_visage/face/face.dart';
import 'package:ovos_gui_visage/face/face_theme.dart';
import 'package:ovos_gui_visage/protocol/core_bus.dart';
import 'package:ovos_gui_visage/shell_overlays.dart';
import 'package:ovos_gui_visage/tap_to_talk.dart';

import 'faults.dart';
import 'recording_bus.dart';

class _ClosedBus extends CoreBus {
  @override
  bool emit(String type, [Json? data]) => false;
}

Json _recorded() => jsonDecode(File('test/fixtures/outgoing/tap_to_talk.jsonl').readAsLinesSync().first) as Json;

/// The compact badge's centre in the frame: 7 px above the bottom edge, 104 px tall (shell_overlays.dart).
const _badgeCentre = Offset(frameWidth / 2, frameHeight - 7 - 52);

/// Where a page control sits: under the full face, above the compact badge's strip.
const _pageControlAt = Offset(frameWidth / 2, 400);

class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  final bus = RecordingBus();
  final face = FaceController();
  late final attention = Attention(face);
  final pressed = <String>[];

  List<String> get listens => [
    for (final type in bus.types)
      if (type == micListenEvent) type,
  ];

  /// The frame with a control in the count badge's corner, a control mid-page, and the attention overlay on top.
  Future<void> pump({bool listenOn = true, bool faceOnPage = false}) async {
    tester.view.physicalSize = const Size(frameWidth, frameHeight);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(attention.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: SizedBox(
            width: frameWidth,
            height: frameHeight,
            child: Stack(
              children: [
                Positioned(top: 4, right: 4, child: _control('corner')),
                Positioned.fromRect(
                  rect: Rect.fromCenter(center: _pageControlAt, width: 120, height: 48),
                  child: _control('page'),
                ),
                AttentionOverlay(
                  attention: attention,
                  face: face,
                  onListen: listenOn ? () => askToListen(bus) : null,
                  faceOnPage: faceOnPage,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Widget _control(String name) => TextButton(onPressed: () => pressed.add(name), child: Text(name));

  Future<void> tapAt(Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Offset get faceCentre => face.theme.geometry.centre;
}

void main() {
  test('what a tap sends matches its fixture: mycroft.mic.listen with no data', () {
    final bus = RecordingBus();
    askToListen(bus);
    final recorded = _recorded();
    expect(bus.types, [recorded['type']]);
    expect(bus.data(0) ?? {}, recorded['data'], reason: 'CoreBus sends an emit with no data as {}');
  });

  test('a closed bus is reported, not swallowed', () async {
    final faults = await collectFaults(() async => askToListen(_ClosedBus()));
    expect(faults, hasLength(1));
    expect('${faults.single.exception}', contains(micListenEvent));
  });

  testWidgets('a tap on the full face asks once; a control outside the face still answers and asks nothing', (tester) async {
    final h = _Harness(tester);
    h.attention.shown = true;
    await h.pump();
    await h.tapAt(h.faceCentre);
    expect(h.listens, [micListenEvent]);
    await h.tapAt(tester.getCenter(find.text('corner')));
    expect(h.pressed, ['corner']);
    expect(h.listens, hasLength(1));
  });

  testWidgets('over a content page the badge is the target; the page\'s own control asks nothing', (tester) async {
    final h = _Harness(tester);
    h.attention
      ..shown = true
      ..compact = true;
    await h.pump();
    await h.tapAt(_badgeCentre);
    expect(h.listens, [micListenEvent]);
    await h.tapAt(_pageControlAt);
    expect(h.pressed, ['page']);
    expect(h.listens, hasLength(1));
  });

  testWidgets('with the face hidden over a page, a tap where it would be reaches the page', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    await h.tapAt(_pageControlAt);
    await h.tapAt(h.faceCentre);
    expect(h.pressed, ['page']);
    expect(h.listens, isEmpty);
  });

  testWidgets('the SYSTEM_face page is the face: a tap on it asks while the overlay is hidden', (tester) async {
    final h = _Harness(tester);
    await h.pump(faceOnPage: true);
    await h.tapAt(h.faceCentre);
    expect(h.listens, [micListenEvent]);
  });

  testWidgets('turned off, the face takes no taps', (tester) async {
    final h = _Harness(tester);
    h.attention.shown = true;
    await h.pump(listenOn: false);
    await h.tapAt(_pageControlAt);
    expect(h.listens, isEmpty);
    expect(h.pressed, ['page'], reason: 'as before tap-to-talk: the overlay passes taps through');
  });

  testWidgets('the face target is a labelled button', (tester) async {
    final h = _Harness(tester);
    h.attention.shown = true;
    await h.pump();
    expect(find.bySemanticsLabel(talkLabel), findsOneWidget);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}
