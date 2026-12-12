/// A tap on the face, or on the resting homescreen's mic button, asks OVOS to listen, as a push-to-talk button does
/// (SCOPE, Input): `mycroft.mic.listen`, with no data, which ovos-dinkum-listener answers by opening the microphone
/// without a wake word.
library;

import 'faults.dart';
import 'protocol/core_bus.dart';

const micListenEvent = 'mycroft.mic.listen';

/// What a screen reader calls the face, and the homescreen's mic button, while a tap on either asks OVOS to listen.
const talkLabel = 'Talk';

void askToListen(CoreBus bus) {
  if (!bus.emit(micListenEvent)) {
    reportFault('tap to talk', StateError('could not send $micListenEvent: the core bus is not connected'));
  }
}
