/// The resting homescreen's mic button, the keyboard button's twin in the other bottom corner: a tap asks OVOS to listen
/// (tap_to_talk.dart), for a homescreen with no face on it to tap.
library;

import 'package:flutter/material.dart';

import '../tap_to_talk.dart' show talkLabel;
import 'command_box.dart' show homeButtonIconSize, homeButtonStyle;

class TalkButton extends StatelessWidget {
  const TalkButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: talkLabel,
    onPressed: onPressed,
    iconSize: homeButtonIconSize,
    style: homeButtonStyle,
    icon: const Icon(Icons.mic_none_outlined, semanticLabel: talkLabel),
  );
}
