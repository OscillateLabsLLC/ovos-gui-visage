import 'package:flutter_test/flutter_test.dart';
import 'package:ovos_gui_visage/face/composed_theme.dart';
import 'package:ovos_gui_visage/face/face_theme.dart';

void main() {
  const left = EyeSlot(Offset(100, 200), 40);
  const right = EyeSlot(Offset(300, 200), 40);
  const layout = FaceLayout(left: left, right: right, mouth: MouthSlot(Offset(200, 400), 200, 100));

  test('the lid line runs from the slot top at 0 to its bottom at 1', () {
    expect(lidLine(left, 0), 160);
    expect(lidLine(left, 0.5), 200);
    expect(lidLine(left, 1), 240);
    expect(lidLine(left, 2), 240);
  });

  test('a lid cuts the top of both eyes, their glow and the gap between them, and leaves the rest of the face', () {
    final kept = belowLids(layout, 0.55);
    for (final slot in layout.eyes) {
      expect(kept.contains(slot.centre + const Offset(0, -30)), isFalse, reason: 'upper eye');
      expect(kept.contains(slot.centre + const Offset(0, -70)), isFalse, reason: 'glow above the eye');
      expect(kept.contains(slot.centre + const Offset(0, 30)), isTrue, reason: 'lower eye');
    }
    expect(kept.contains(const Offset(200, 400)), isTrue, reason: 'mouth');
    expect(kept.contains(const Offset(200, 180)), isFalse, reason: 'between the eyes, above the lid line');
    expect(kept.contains(const Offset(200, 230)), isTrue, reason: 'between the eyes, below it');
  });
}
