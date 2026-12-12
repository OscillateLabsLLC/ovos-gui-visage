/// Built-in idle when no namespace has a page (SPEC 7.1): the local clock.
library;

import 'package:flutter/material.dart';

import '../widgets/circle.dart';
import '../widgets/device_clock.dart';

export '../widgets/device_clock.dart' show clockLine, dateLine;

class BlankPage extends StatelessWidget {
  const BlankPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StaggerEnter(mainAxisSize: MainAxisSize.max, children: [DeviceClock()]);
  }
}
