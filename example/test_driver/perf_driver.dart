// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The perf drive host half: run once per arm/run, write the app's reported
// data (the frame-timing summary plus the glass, bar and window keys the test
// adds) to the path PERF_OUT names.
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

const List<String> _reportKeys = [
  'glass',
  'glass_available',
  'native_bars',
  'window',
  'performance',
];

Future<void> main() async {
  final out = Platform.environment['PERF_OUT'];
  if (out == null || out.isEmpty) {
    stderr.writeln('PERF_OUT must name the JSON output file');
    exit(2);
  }
  // A failed run must leave no earlier run's JSON behind under its name.
  final file = File(out);
  if (file.existsSync()) file.deleteSync();
  await integrationDriver(
    responseDataCallback: (Map<String, dynamic>? data) async {
      final missing = [
        for (final key in _reportKeys)
          if (data == null || !data.containsKey(key)) key,
      ];
      if (missing.isNotEmpty) {
        // integrationDriver exits 0 after this callback on a passing test.
        stderr.writeln(
          'perf drive: the test passed but its report lacks '
          '${missing.join(', ')}; nothing was written to ${jsonEncode(out)}. '
          'Drive --target=integration_test/perf_test.dart, which reports '
          'every key.',
        );
        exit(1);
      }
      await file.parent.create(recursive: true);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data),
      );
    },
  );
}
