// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeBlock's onCopy: one field for a void or Future write, whose
// returned future the block awaits. Taking the call's outcome as a value
// compiles only with FutureOr<void> Function()?: a VoidCallback's call is a
// void expression.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _code = 'cargo build --release';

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
        home: Center(
          child: CloudyCodeBlock(code: _code, onCopy: write),
        ),
      ),
    );
    final block = tester.widget<CloudyCodeBlock>(find.byType(CloudyCodeBlock));
    // The field's own static type decides this line: only
    // FutureOr<void> Function()? lets the call's outcome be used here.
    final outcome = block.onCopy!();
    expect(outcome, isA<Future<void>>());
    expect(writes, 1);
    await tester.pump();
  });
}
