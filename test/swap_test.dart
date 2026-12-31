// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySwap: a thing that changes in one place keeps its state and shows one
// content at a time.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(body: Center(child: child)),
);

List<String> _labels(WidgetTester tester) {
  final root = tester
      .binding
      .renderViews
      .first
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  final seen = <String>[];
  void walk(SemanticsNode node) {
    final label = node.getSemanticsData().label;
    if (label.isNotEmpty) seen.add(label);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(root);
  return seen;
}

Future<void> _rest(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

class _Counted extends StatefulWidget {
  /// Constructs a widget that counts the taps on it.
  // ignore: unnecessary_type_name_in_constructor
  const _Counted(this.name);

  final String name;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => taps++),
    child: Text('${widget.name} $taps'),
  );
}

void main() {
  testWidgets('an equal value keeps the content and its state, and another '
      'shows one content alone', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudySwap<String>(
          value: 'a',
          builder: (context, value) => _Counted(value),
        ),
      ),
    );
    await tester.tap(find.text('a 0'));
    await tester.pump();
    expect(find.text('a 1'), findsOneWidget);
    await tester.pumpWidget(
      _app(
        CloudySwap<String>(
          value: 'a',
          builder: (context, value) => _Counted(value),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('a 1'), findsOneWidget);
    expect(find.text('a 0'), findsNothing);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudySwap<String>(
          value: 'b',
          builder: (context, value) => _Counted(value),
        ),
      ),
    );
    await tester.pump();
    expect(_labels(tester).any((l) => l.contains('a 1')), isFalse);
    expect(_labels(tester).any((l) => l.contains('b 0')), isTrue);
    await _rest(tester);
    expect(find.text('a 1'), findsNothing);
    expect(find.text('b 0'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a change back while the old content goes brings it with its '
      'state', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudySwap<String>(
          value: 'a',
          builder: (context, value) => _Counted(value),
        ),
      ),
    );
    await tester.tap(find.text('a 0'));
    await tester.pump();
    await tester.pumpWidget(
      _app(
        CloudySwap<String>(
          value: 'b',
          builder: (context, value) => _Counted(value),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(
      _app(
        CloudySwap<String>(
          value: 'a',
          builder: (context, value) => _Counted(value),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('a 1'), findsOneWidget);
    await _rest(tester);
    expect(find.text('a 1'), findsOneWidget);
    expect(find.text('b 0'), findsNothing);
  });
}
