import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovos_gui_visage/protocol/core_bus.dart';

import 'recording_bus.dart';

/// A recorded answer fixture (`test/fixtures/outgoing/<name>.jsonl`): per line, what was `asked` on the live bus and the
/// `answer` Visage sent back.
List<Json> recordedAnswers(String name) => [
  for (final line in File('test/fixtures/outgoing/$name.jsonl').readAsLinesSync()) jsonDecode(line) as Json,
];

/// Each recorded question, delivered to [bus]; the answers come back as recorded, less the `source` CoreBus adds.
void expectRecordedAnswers(RecordingBus bus, List<Json> recorded) {
  for (final line in recorded) {
    final asked = line['asked'] as Json;
    bus.handlers[asked['type']]!(asked);
  }
  expect(bus.answers, [
    for (final line in recorded)
      [
        (line['answer'] as Json)['type'],
        (line['answer'] as Json)['data'],
        {...(line['answer'] as Json)['context'] as Map}..remove('source'),
      ],
  ]);
}
