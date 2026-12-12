import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovos_gui_visage/attention.dart';
import 'package:ovos_gui_visage/face/face.dart';
import 'package:ovos_gui_visage/face/face_remote.dart';
import 'package:ovos_gui_visage/face/face_spec.dart';
import 'package:ovos_gui_visage/face/face_theme.dart';
import 'package:ovos_gui_visage/outcome.dart';
import 'package:ovos_gui_visage/protocol/wire_protocol.dart';
import 'package:ovos_gui_visage/screen_frame.dart';
import 'package:ovos_gui_visage/screen_input.dart';
import 'package:ovos_gui_visage/state/gui_state.dart';
import 'package:ovos_gui_visage/tap_to_talk.dart';
import 'package:ovos_gui_visage/volume.dart';
import 'package:ovos_gui_visage/widgets/command_box.dart';
import 'package:ovos_gui_visage/widgets/home_chips.dart';
import 'package:ovos_gui_visage/widgets/notification_actions.dart';
import 'package:ovos_gui_visage/widgets/notification_popups.dart';
import 'package:ovos_gui_visage/widgets/talk_button.dart';
import 'package:ovos_gui_visage/window/peek.dart';
import 'package:ovos_gui_visage/window/window_config.dart';
import 'package:ovos_gui_visage/window/window_remote.dart';

import 'faults.dart';
import 'recording_bus.dart';

const _home = 'ovos-skill-homescreen.openvoiceos';

/// The stock homescreen as the legacy protocol brings it up: its idle page, the time and the date, and no weather.
const _restingHomescreen = <Json>[
  {
    'type': 'mycroft.session.list.insert',
    'namespace': 'mycroft.system.active_skills',
    'position': 0,
    'data': [
      {'skill_id': _home},
    ],
  },
  {
    'type': 'mycroft.gui.list.insert',
    'namespace': _home,
    'position': 0,
    'data': [
      {'url': 'idle.qml', 'page': 'idle'},
    ],
  },
  {
    'type': 'mycroft.session.set',
    'namespace': _home,
    'data': {
      'time_string': '22:28',
      'weekday_string': 'Saturday',
      'day_string': '10',
      'month_string': 'October',
      'dateFormat': 'DMY',
      'weather_api_enabled': false,
    },
  },
];

const _contentPage = <Json>[
  {
    'type': 'mycroft.session.list.insert',
    'namespace': 'mycroft.system.active_skills',
    'position': 0,
    'data': [
      {'skill_id': 'ovos-skill-date-time.openvoiceos'},
    ],
  },
  {
    'type': 'mycroft.gui.list.insert',
    'namespace': 'ovos-skill-date-time.openvoiceos',
    'position': 0,
    'data': [
      {'url': 'time.qml', 'page': 'time'},
    ],
  },
];

Json _recorded() => jsonDecode(File('test/fixtures/outgoing/tap_to_talk.jsonl').readAsLinesSync().first) as Json;

class _ClosedBus extends RecordingBus {
  @override
  bool emit(String type, [Json? data]) => false;
}

/// The real screen frame over the homescreen's idle page, wired as main.dart wires it, with one stored notification so
/// the count badge shows.
class _Frame {
  _Frame(this.tester, {RecordingBus? bus}) : bus = bus ?? RecordingBus();

  final WidgetTester tester;
  final RecordingBus bus;
  final state = GuiState();
  final face = FaceController();
  late final attention = Attention(face);
  final peek = PeekController(enabled: false);
  final popups = NotificationPopups();
  final outcome = OutcomeModel();
  late final volume = VolumeModel(ask: () => true);
  final storage = ValueNotifier<List<Json>>([
    {'sender': 'test', 'text': 'stored'},
  ]);
  late final input = ScreenInput(
    state: state,
    bus: bus,
    sendGui: (_) => true,
    requestFocus: (_, _) => true,
    peek: peek,
    window: WindowRemote(
      bus,
      peek,
      initial: const WindowConfig(),
      persist: (_) async {},
      effects: WindowEffects(mode: (_, {required expanded, required from}) async {}, visible: (_) async {}),
    ),
    dispatchMenu: (_) {},
    onChanged: () {},
    storage: storage,
  );

  List<String> get listens => [
    for (final type in bus.types)
      if (type == micListenEvent) type,
  ];

  void apply(List<Json> messages) {
    for (final message in messages) {
      state.apply(message);
    }
  }

  Future<void> pump({bool tapToTalk = true, bool typeOnHome = true}) async {
    tester.view.physicalSize = const Size(frameWidth, frameHeight);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    attention.setCompact(isContentPage(state.current(), state.idleNamespace));
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: ScreenFrame(
            parts: FrameParts(
              state: state,
              attention: attention,
              face: face,
              remote: FaceRemote(bus, face, initial: FaceSpec.parse(null), persist: (_) async {}),
              commands: input.commands,
              send: (_) => true,
              connected: true,
              protocol: ChosenProtocol.legacy,
              captions: null,
              outcome: outcome,
              volume: volume,
              popups: popups,
              notifications: NotificationActions(bus: bus, popups: popups),
              notificationList: input.notificationList,
              listShown: input.notificationList.isOpen,
              expanded: true,
              kiosk: false,
              typeOnHome: typeOnHome,
              input: input,
              onTryOn: (_) {},
              listen: tapToTalk ? input.listen : null,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tap(Finder target) async {
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 500));
  }
}

final _mic = find.byTooltip(talkLabel);
final _keyboard = find.byType(CommandButton);
final _count = find.byType(CountBadge);

void main() {
  testWidgets('the resting homescreen has a mic button in the bottom left; a tap sends the fixture once', (tester) async {
    final f = _Frame(tester)..apply(_restingHomescreen);
    await f.pump();
    expect(find.text('22:28'), findsOneWidget, reason: 'the idle page is on screen, with no face');
    expect(f.attention.shown, isFalse);
    expect(_mic, findsOneWidget);
    final mic = tester.getRect(find.byType(TalkButton));
    final keyboard = tester.getRect(_keyboard);
    expect(mic.left, frameWidth - keyboard.right, reason: 'mirrors the keyboard button across the frame');
    expect(mic.bottom, keyboard.bottom);
    expect(mic.size, keyboard.size);
    await f.tap(_mic);
    final recorded = _recorded();
    expect(f.bus.types, [recorded['type']]);
    expect(f.bus.data(0) ?? {}, recorded['data']);
  });

  testWidgets('the mic button is a labelled button', (tester) async {
    final semantics = tester.ensureSemantics();
    final f = _Frame(tester)..apply(_restingHomescreen);
    await f.pump();
    expect(find.bySemanticsLabel(talkLabel), findsOneWidget);
    // The frame's long press (try-on) is an unlabelled node of its own, so the guideline cannot run over the frame.
    expect(
      tester.getSemantics(find.bySemanticsLabel(talkLabel)),
      isSemantics(label: talkLabel, tooltip: talkLabel, isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('the mic button shows without the keyboard button too', (tester) async {
    final f = _Frame(tester)..apply(_restingHomescreen);
    await f.pump(typeOnHome: false);
    expect(_keyboard, findsNothing);
    expect(_mic, findsOneWidget);
  });

  testWidgets('with tap-to-talk off there is no mic button', (tester) async {
    final f = _Frame(tester)..apply(_restingHomescreen);
    await f.pump(tapToTalk: false);
    expect(_mic, findsNothing);
    expect(_keyboard, findsOneWidget);
  });

  testWidgets('a content page has no mic button: the badge face takes the tap there', (tester) async {
    final f = _Frame(tester)
      ..apply(_restingHomescreen)
      ..apply(_contentPage);
    await f.pump();
    expect(find.text('22:28'), findsNothing);
    expect(_mic, findsNothing);
  });

  testWidgets('the keyboard button and the notification count still work and ask nothing', (tester) async {
    final f = _Frame(tester)..apply(_restingHomescreen);
    await f.pump();
    await f.tap(_count);
    expect(f.input.notificationList.isOpen, isTrue);
    await f.tap(_keyboard);
    expect(f.input.commands.isOpen, isTrue);
    expect(f.listens, isEmpty);
  });

  testWidgets('a closed bus is reported when the mic button is tapped', (tester) async {
    final f = _Frame(tester, bus: _ClosedBus())..apply(_restingHomescreen);
    await f.pump();
    final faults = await collectFaults(() => f.tap(_mic));
    expect(faults, hasLength(1));
    expect('${faults.single.exception}', contains(micListenEvent));
  });
}
