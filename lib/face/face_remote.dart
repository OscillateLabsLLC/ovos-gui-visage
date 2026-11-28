/// The face over the bus: anyone on the OVOS messagebus can read and change it, which is how the picker page and a
/// voice skill drive it without touching the display. Client-only message names; nothing in OVOS sends them.
///
/// - `visage.face.set` with any of `preset`, `eyes`, `mouth`, `mouthSize`, `backdrop`, `colours` changes those parts;
///   `colours` is a colourway name or an object of `#RRGGBB` tokens.
/// - `visage.face.get` asks for the state.
/// - `visage.face.state` is the answer to both and to every change: the spec, its preset name if it has one, and the
///   names available for each part.
/// - `visage.face.get.response` and `visage.face.set.response` carry the same state back to the asker, the usual
///   OVOS way, for a caller that waits for an answer (a control panel page).
/// - `visage.face.picker` opens the picker page on this display, as the menu bar item's Face picker… does.
/// - `visage.face.expression` with `name` (`blink`, `surprised`, `sleepy`) and optional `seconds` shows that expression
///   for a moment, then the face goes back; nothing is saved.
library;

import 'dart:async';

import '../faults.dart';
import '../protocol/core_bus.dart';
import 'face.dart';
import 'face_palette.dart';
import 'face_spec.dart';
import 'styles.dart';

const faceSetMessage = 'visage.face.set';
const faceGetMessage = 'visage.face.get';
const faceStateMessage = 'visage.face.state';
const facePickerMessage = 'visage.face.picker';
const faceExpressionMessage = 'visage.face.expression';

/// The longest an expression asked for over the bus is held.
const maxExpression = Duration(seconds: 30);

typedef FacePersist = Future<void> Function(FaceSpec spec);

/// Opens the picker page; face_picker.dart on the app, a fake in tests.
typedef FacePicker = Future<void> Function();

class FaceRemote {
  FaceRemote(this.bus, this.controller, {required FaceSpec initial, required this.persist, this.picker, this.log})
    : _spec = initial {
    bus.on(faceSetMessage, (message) {
      _onSet(message);
      answer(message);
    });
    bus.on(faceGetMessage, (message) {
      announce();
      answer(message);
    });
    bus.on(facePickerMessage, (_) => openPicker());
    bus.on(faceExpressionMessage, _onExpression);
    unawaited(bus.whenConnected.then((_) => announce()));
  }

  final CoreBus bus;
  final FaceController controller;
  final FacePersist persist;
  final FacePicker? picker;
  final void Function(String)? log;
  FaceSpec _spec;

  FaceSpec get spec => _spec;

  void _onSet(Json message) {
    final data = message['data'];
    if (data is! Map) {
      reportFault('$faceSetMessage without an object payload', FormatException('$message'));
      return;
    }
    apply(_spec.merge(data));
  }

  void _onExpression(Json message) {
    final data = message['data'];
    final name = data is Map ? data['name'] : null;
    final seconds = data is Map ? data['seconds'] : null;
    final length = seconds is num && seconds > 0 ? Duration(milliseconds: (seconds * 1000).round()) : null;
    final held = length != null && length > maxExpression ? maxExpression : length;
    if (name is String && controller.express(name, length: held)) return log?.call('face: $name');
    reportFault('$faceExpressionMessage without a known name', FormatException('$message'));
  }

  /// Shows [next], remembers it for the next start, and tells the bus.
  void apply(FaceSpec next) {
    _spec = next;
    controller.theme = next.theme();
    log?.call('face is now $next');
    persist(next).catchError((Object err, StackTrace stack) => reportFault('saving the face to the config file', err, stack));
    announce();
  }

  /// Opens the picker page; a display without one, or a picker that fails, is reported.
  void openPicker() {
    final picker = this.picker;
    if (picker == null) return reportFault('opening the face picker', StateError('this display has no face picker'));
    log?.call('face picker: opening');
    picker().catchError((Object err, StackTrace stack) => reportFault('opening the face picker', err, stack));
  }

  void announce() => bus.emit(faceStateMessage, state());

  /// The state back to whoever sent [message], on `<type>.response`.
  void answer(Json message) => bus.respond(message, state());

  Json state() => {
    ..._spec.toJson(),
    'preset': _spec.presetName,
    'available': {
      'eyes': eyeStyles.keys.toList(),
      'mouth': mouthStyles.keys.toList(),
      'mouthSize': mouthSizes.keys.toList(),
      'backdrop': backdrops.keys.toList(),
      'colours': facePalettes.keys.toList(),
      'preset': facePresets.keys.toList(),
      'expression': FaceController.expressions,
    },
  };
}
