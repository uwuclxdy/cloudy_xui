// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A log keeps its height and its reader's place, wraps what is too long, and
// is copied with its own line breaks alone.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String _log(int lines) =>
    [for (var i = 0; i < lines; i++) '14:02 line $i ${'and more ' * (i % 9)}']
        .join('\n');

const CloudyCodeHead _head = CloudyCodeHead(fileName: 'edge-1.log');

final Finder _box = find.byKey(const ValueKey('cloudyLogView'));

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: TargetPlatform.linux),
    home: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 360, child: child),
    ),
  ),
);

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _box, matching: find.byType(Scrollable)),
    )
    .position;

void main() {
  testWidgets('it stops at 480, its strip on top of that, and a place in it '
      'survives more lines and a strip that comes', (tester) async {
    await _pump(tester, CloudyLogView(text: _log(80)));
    expect(tester.getSize(find.byType(CloudyLogView)), const Size(360, 480));
    _position(tester).jumpTo(200);
    await _pump(tester, CloudyLogView(text: _log(90), head: _head));
    expect(_position(tester).pixels, 200);
    expect(tester.getSize(_box).height, 480);
    // Ten over its words, eighteen for them, six under them.
    const strip = 10 + 18 + 6;
    expect(tester.getSize(find.byType(CloudyLogView)).height, 480 + strip);
    // In less room than that the lines give way, never the strip.
    await _pump(
      tester,
      SizedBox(
        height: 200,
        child: CloudyLogView(text: _log(90), head: _head),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_box).height, 200 - strip);
  });

  testWidgets('a copy of a log that wraps holds its own line breaks alone', (
    tester,
  ) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pump(tester, CloudyLogView(text: _log(60)));
    await tester.tapAt(tester.getTopLeft(_box) + const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 500));
    for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyC]) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
    }
    expect(copied, _log(60));
  });
}
