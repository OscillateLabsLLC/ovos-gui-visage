/// Everything ~/.config/ovos-gui-visage/config.json and the environment decide at startup (on the web, the page's query
/// instead): the window mode, the face, captions, the language of typed commands and the GUI protocol. Pure; the desktop
/// reads and writes the file in window/window_shell_io.dart.
library;

import 'face/face_spec.dart';
import 'faults.dart';
import 'motion_setting.dart';
import 'protocol/wire_protocol.dart';
import 'window/window_config.dart';

export 'motion_setting.dart' show MotionSetting, motionBuilder;

class AppConfig {
  const AppConfig({
    this.window = const WindowConfig(),
    this.face = FaceSpec.visage,
    this.captions = false,
    this.lang,
    this.protocol = WireProtocol.auto,
    this.gui1Url,
    this.frameLog = false,
    this.motion = MotionSetting.full,
    this.tapToTalk = true,
  });

  /// [json] is the whole file (or null); [env] wins over it. `face` is a preset name, `eyes+mouth` tokens or an
  /// object (face/face_spec.dart); `VISAGE_FACE` takes the string forms. `captions` (`VISAGE_CAPTIONS`) is a flag, off by default;
  /// `lang` (`VISAGE_LANG`) a language tag. `protocol` (`VISAGE_PROTOCOL`) is `auto`, `gui1` or `legacy`; `gui1Url`
  /// (`VISAGE_GUI1_URL`) moves the GUI-1 endpoint off the bus host's port 18182. `VISAGE_FRAME_LOG`, a flag in the
  /// environment only, turns on the frame-timing log (frame_log.dart). `motion` (`VISAGE_MOTION`) is `full` or `cut`
  /// (motion_setting.dart). `tapToTalk` (`VISAGE_TAP_TO_TALK`) is a flag, on by default.
  factory AppConfig.from(Map<String, dynamic>? json, Map<String, String> env) => AppConfig(
    window: WindowConfig.from(json?['window'] as Map<String, dynamic>?, env),
    face: FaceSpec.parse(env['VISAGE_FACE'] ?? json?['face']),
    captions: _flag('captions', env['VISAGE_CAPTIONS'] ?? json?['captions']) ?? false,
    lang: _lang(env['VISAGE_LANG'] ?? json?['lang']),
    protocol: _protocol(env['VISAGE_PROTOCOL'] ?? json?['protocol']),
    gui1Url: _wsUrl('gui1Url', env['VISAGE_GUI1_URL'] ?? json?['gui1Url']),
    frameLog: _flag('frameLog', env['VISAGE_FRAME_LOG']) ?? false,
    motion: _motion(env['VISAGE_MOTION'] ?? json?['motion']),
    tapToTalk: _flag('tapToTalk', env['VISAGE_TAP_TO_TALK'] ?? json?['tapToTalk']) ?? true,
  );

  final WindowConfig window;
  final FaceSpec face;

  /// Show the heard utterance and the spoken reply as text.
  final bool captions;

  /// The language a typed command is sent in; unset leaves it to OVOS's own default.
  final String? lang;

  final WireProtocol protocol;

  /// Null leaves the GUI-1 endpoint to the platform (protocol/endpoints.dart).
  final Uri? gui1Url;

  /// Log late frames and a timing summary (frame_log.dart).
  final bool frameLog;

  /// `cut` makes every move a cut, for slow hardware.
  final MotionSetting motion;

  /// A tap on the face, the attention badge or the homescreen's mic button asks OVOS to listen (tap_to_talk.dart).
  final bool tapToTalk;
}

/// The query parameters the web build reads, and the environment variable each one stands for.
const queryKeys = {
  'face': 'VISAGE_FACE',
  'captions': 'VISAGE_CAPTIONS',
  'lang': 'VISAGE_LANG',
  'motion': 'VISAGE_MOTION',
  'protocol': 'VISAGE_PROTOCOL',
  'gui1Url': 'VISAGE_GUI1_URL',
  'tapToTalk': 'VISAGE_TAP_TO_TALK',
};

/// The web build has no config file or environment; the page address names the config file's keys instead
/// (`?face=mark1&captions=on&lang=da-DK&motion=cut&tapToTalk=0`), as it names the bus (protocol/endpoints_web.dart).
/// They are read like the environment, and nothing is written back.
AppConfig appConfigFromQuery(Map<String, String> query) => AppConfig.from(null, {
  for (final entry in queryKeys.entries)
    if (query[entry.key] != null) entry.value: query[entry.key]!,
});

MotionSetting _motion(Object? value) {
  try {
    return motionSettingFrom(value) ?? MotionSetting.full;
  } on ArgumentError catch (err) {
    reportFault('config: motion, using full', err);
    return MotionSetting.full;
  }
}

WireProtocol _protocol(Object? value) {
  try {
    return wireProtocolFrom(value) ?? WireProtocol.auto;
  } on ArgumentError catch (err) {
    reportFault('config: protocol, using auto', err);
    return WireProtocol.auto;
  }
}

/// A `ws://` or `wss://` URL; anything else is reported and treated as unset.
Uri? _wsUrl(String name, Object? value) {
  if (value == null) return null;
  final url = Uri.tryParse('$value'.trim());
  if (url != null && (url.scheme == 'ws' || url.scheme == 'wss') && url.host.isNotEmpty) return url;
  reportFault('config: $name is not a ws:// URL, using the default', ArgumentError.value(value, name));
  return null;
}

String? _lang(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;

const _onWords = {'1', 'true', 'yes', 'on'};
const _offWords = {'0', 'false', 'no', 'off'};

/// A JSON boolean or one of the on/off words; anything else is reported and treated as unset.
bool? _flag(String name, Object? value) {
  if (value == null || value is bool) return value as bool?;
  final word = '$value'.trim().toLowerCase();
  if (_onWords.contains(word)) return true;
  if (_offWords.contains(word)) return false;
  reportFault('config: $name is not a flag, using the default', ArgumentError.value(value, name));
  return null;
}
