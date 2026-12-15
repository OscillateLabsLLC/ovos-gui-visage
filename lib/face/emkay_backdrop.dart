/// The Emkay face: the bare screen with the parts placed as on the Emkay app icon (emkay-voice/design icons/emkay.svg,
/// a 512 box), scaled by [emkayScale] around the face centre, and a badge that is the icon's rounded square rather than
/// a disc. It pairs with the lens eyes and the smile mouth (styles.dart).
library;

import 'dart:ui';

import 'face_theme.dart';

/// Frame pixels per icon unit: the eyes span about the width of the visage eyes.
const emkayScale = 1.25;

/// Icon units: the box, the eye centres and ring radius, and the smile's corners and depth.
const _icon = 512.0;
const _iconCentre = _icon / 2;
const _eyeDx = 90.0;
const _eyeY = 210.0;
const _ringRadius = 56.0;
const _smileY = 352.0;
const _smileDepth = 25.0;
const _smileWidth = 140.0;
const _corner = 96.0;

/// The lens ring is 57 of a 71 slot (styles/lens_eyes.dart); the rest smile is 112 of the 200 viseme box.
const _lensRing = 57 / 71;
const _restSmile = 112 / 200;

const _centre = Offset(frameWidth / 2, 310);

double _y(double iconY) => _centre.dy + (iconY - _iconCentre) * emkayScale;

class EmkayBackdrop implements FaceBackdrop {
  const EmkayBackdrop();

  static final layoutFull = FaceLayout(
    left: EyeSlot(Offset(_centre.dx - _eyeDx * emkayScale, _y(_eyeY)), _ringRadius * emkayScale / _lensRing),
    right: EyeSlot(Offset(_centre.dx + _eyeDx * emkayScale, _y(_eyeY)), _ringRadius * emkayScale / _lensRing),
    // The viseme box centre is the bottom of the rest smile.
    mouth: MouthSlot(
      Offset(_centre.dx, _y(_smileY + _smileDepth)),
      _smileWidth * emkayScale / _restSmile,
      _smileWidth * emkayScale / _restSmile / 2,
    ),
  );

  @override
  FaceGeometry get geometry =>
      FaceGeometry(top: _centre.dy - 165, height: 330, badgeRadius: _iconCentre * emkayScale, badgeCorner: _corner * emkayScale);

  @override
  FaceLayout layout(bool compact) => layoutFull;

  @override
  double maxMouthScale(bool compact) => 1.4;

  @override
  void paint(Canvas canvas, FaceFrame frame) {}
}
