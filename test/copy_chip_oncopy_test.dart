// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCopyChip's onCopy: one field for a void or Future write, whose
// returned future the chip awaits. Taking the call's outcome as a value
// compiles only with FutureOr<void> Function()?: a VoidCallback's call is a
// void expression.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _host = 'box.example.ts.net:8443';

void main() {
  testWidgets('onCopy hands its write back as a FutureOr value', (
    tester,
  ) async {
    var writes = 0;
    Future<void> write() {
      writes++;
      return Future<void>.value();
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: Center(
            child: CloudyCopyChip(value: _host, onCopy: write),
          ),
        ),
      ),
    );
    final chip = tester.widget<CloudyCopyChip>(find.byType(CloudyCopyChip));
    // The field's own static type decides this line: only
    // FutureOr<void> Function()? lets the call's outcome be used here.
    final outcome = chip.onCopy!();
    expect(outcome, isA<Future<void>>());
    expect(writes, 1);
    await tester.pump();
  });
}
