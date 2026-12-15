import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovos_gui_visage/face/face.dart';
import 'package:ovos_gui_visage/face/face_badge.dart';
import 'package:ovos_gui_visage/face/emkay_backdrop.dart';
import 'package:ovos_gui_visage/face/face_spec.dart';
import 'package:ovos_gui_visage/face/face_theme.dart';

void main() {
  for (final preset in ['visage', 'mark1', 'emkay']) {
    testWidgets('the $preset badge fills a small square with the compact face, centred on the disc', (tester) async {
      final controller = FaceController(theme: FaceSpec.parse(preset).theme());
      await tester.pumpWidget(
        Center(
          child: SizedBox.square(dimension: 96, child: FaceBadge(controller: controller)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final face = tester.widget<Face>(find.byType(Face));
      expect(face.compact, isTrue);
      final fitted = tester.getRect(find.byType(FittedBox));
      expect(fitted.size, const Size(96, 96));
      final geometry = controller.theme.geometry;
      final scale = 96 / (2 * geometry.badgeRadius);
      final faceRect = tester.getRect(find.byType(Face));
      expect(faceRect.topLeft + geometry.centre * scale, offsetMoreOrLessEquals(fitted.center));
      expect(tester.takeException(), isNull);
    });
  }

  test('the disc faces keep a round badge; the emkay badge is the app icon rounded square', () {
    for (final preset in ['visage', 'mark1']) {
      final badge = FaceSpec.parse(preset).theme().geometry.badge;
      expect(badge.tlRadiusX, badge.width / 2);
    }
    final badge = FaceSpec.parse('emkay').theme().geometry.badge;
    expect(badge.width, 512 * emkayScale);
    expect(badge.tlRadiusX / badge.width, 96 / 512);
  });

  test('the emkay parts sit where the app icon has them', () {
    final layout = EmkayBackdrop.layoutFull;
    final centre = FaceSpec.parse('emkay').theme().geometry.centre;
    expect(layout.right.centre.dx - layout.left.centre.dx, 180 * emkayScale);
    expect(layout.left.centre.dy, closeTo(centre.dy + (210 - 256) * emkayScale, 1e-9));
    expect(layout.left.radius * 57 / 71, closeTo(56 * emkayScale, 1e-9));
    expect(layout.mouth.width * 112 / 200, closeTo(140 * emkayScale, 1e-9));
    expect(layout.mouth.centre.dx, frameWidth / 2);
  });
}
