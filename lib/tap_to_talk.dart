/// A tap on the face asks OVOS to listen, as a push-to-talk button does (SCOPE, Input): `mycroft.mic.listen`, with no
/// data, which ovos-dinkum-listener answers by opening the microphone without a wake word.
library;

import 'faults.dart';
import 'protocol/core_bus.dart';

const micListenEvent = 'mycroft.mic.listen';

void askToListen(CoreBus bus) {
  if (!bus.emit(micListenEvent)) {
    reportFault('tap to talk', StateError('could not send $micListenEvent: the core bus is not connected'));
  }
}
