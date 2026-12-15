import 'package:flutter/material.dart';

import 'attention.dart';
import 'face/face.dart';
import 'face/face_badge.dart';
import 'face/face_theme.dart';
import 'tap_to_talk.dart' show talkLabel;
import 'theme.dart';
import 'widgets/circle.dart' show motionReduced;
import 'widgets/dot_collapse.dart';

export 'tap_to_talk.dart' show talkLabel;

const _badgeHeight = 104.0;
const _badgeGap = 7.0;
const _fade = Duration(milliseconds: 400);

/// The face stays opaque while it collapses (DotCollapse), and the dot fades in the time left of the fade.
final _afterCollapse = Interval(dotCollapse.inMilliseconds / _fade.inMilliseconds, 1);

/// Content pages keep this much of the bottom free for the badge (SPEC 5.3: badge plus a 7 px gap above and below).
const attentionStrip = _badgeHeight + 2 * _badgeGap;

/// The collapsed peek window: the resting badge alone in a square frame; a tap expands it for a while.
class PeekBadge extends StatelessWidget {
  const PeekBadge({super.key, required this.face, required this.onTap});

  final FaceController face;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: FittedBox(
        child: SizedBox.square(
          dimension: frameWidth,
          child: FaceBadge(controller: face),
        ),
      ),
    );
  }
}

/// The face over the page: full and dimming over idle, else scaled into a disc at the bottom centre (SPEC 5.3). When it
/// goes, it collapses to a dot at its centre (DotCollapse) and only then fades, so a page arriving at the same moment
/// expands out of the line where the dot ended. Under reduced motion the face comes and goes at once.
class AttentionOverlay extends StatelessWidget {
  const AttentionOverlay({super.key, required this.attention, required this.face, this.onListen, this.faceOnPage = false});

  final Attention attention;
  final FaceController face;

  /// A tap on the face, full or as the badge; null where tap-to-talk is off or the face must not take taps.
  final VoidCallback? onListen;

  /// The page on screen is the face itself (SYSTEM_face), which a tap reaches while the overlay is hidden.
  final bool faceOnPage;

  /// Only the face takes a tap: the scrim and the page around the badge pass every touch through to the page.
  @override
  Widget build(BuildContext context) {
    final geometry = face.theme.geometry;
    return AnimatedOpacity(
      opacity: attention.shown ? 1 : 0,
      duration: motionReduced(context) ? Duration.zero : _fade,
      curve: attention.shown ? Curves.linear : _afterCollapse,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              color: attention.compact ? Colors.transparent : VisageColors.scrim,
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            transform: _placement(geometry),
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: DotCollapse(
                    collapsed: !attention.shown,
                    centre: geometry.centre,
                    child: BadgeFace(controller: face, compact: attention.compact),
                  ),
                ),
                if (_listen case final listen?) _TalkTarget(geometry: geometry, compact: attention.compact, onTap: listen),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The face is tappable where it can be seen: shown by the overlay, or as the page itself.
  VoidCallback? get _listen => attention.shown || faceOnPage ? onListen : null;

  /// Full size in place, or scaled into the badge at the bottom centre over a content page.
  Matrix4 _placement(FaceGeometry geometry) {
    final scale = attention.compact ? _badgeHeight / (2 * geometry.badgeRadius) : 1.0;
    final badgeCentre = Offset(frameWidth / 2, frameHeight - _badgeGap - _badgeHeight / 2);
    final shift = attention.compact ? badgeCentre - geometry.centre : Offset.zero;
    return Matrix4.translationValues(shift.dx, shift.dy, 0)
      ..translateByDouble(geometry.centre.dx, geometry.centre.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-geometry.centre.dx, -geometry.centre.dy, 0, 1);
  }
}

/// The face's own round in frame coordinates, moved and scaled with it: the badge's disc (or rounded square) when
/// compact, else the face's height, so a full face leaves the homescreen's corner controls (the notification count,
/// the keyboard) to the page.
class _TalkTarget extends StatelessWidget {
  const _TalkTarget({required this.geometry, required this.compact, required this.onTap});

  final FaceGeometry geometry;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = compact ? geometry.badgeRadius : geometry.height / 2;
    final target = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: const SizedBox.expand());
    final corner = compact ? geometry.badgeCorner : null;
    return Positioned.fromRect(
      rect: Rect.fromCircle(center: geometry.centre, radius: radius),
      child: Semantics(
        button: true,
        label: talkLabel,
        child: corner == null ? ClipOval(child: target) : ClipRRect(borderRadius: BorderRadius.circular(corner), child: target),
      ),
    );
  }
}
