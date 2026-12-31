// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('spoken options keep their original answer keys', (tester) async {
    const question = 'Use `sid` or **both**?';
    const option = '**both**';
    final replies = <List<CloudyAnswer>>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: Column(
            children: [
              CloudyQuestionCard(
                questions: const [
                  CloudyQuestion(
                    question,
                    options: [CloudyQuestionOption(option, note: 'Runs `npm`')],
                  ),
                ],
                onAnswer: replies.add,
              ),
              CloudyAskBar(
                title: question,
                marks: true,
                others: 2,
                words: CloudyAskWords(others: (n) => '$n left'),
                onOpen: () {},
                child: const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Use sid or both?, 2 left'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('both, Runs npm'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(replies, [
      [
        const CloudyAnswer(question, options: [option]),
      ],
    ]);
  });

  testWidgets('a long title beside a count that comes is laid out once, for '
      'the width it ends with, and the bar glides to its height', (
    tester,
  ) async {
    Widget app(int others) => MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 393,
            child: CloudyAskBar(
              title: 'How should the old `sid` cookie go away?',
              marks: true,
              others: others,
              onOpen: () {},
              child: const SizedBox(height: 50),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(0));
    await tester.pumpAndSettle();
    final rest = tester.getSize(find.byType(CloudyAskBar)).height;
    await tester.pumpWidget(app(1));
    final seen = <double>[tester.getSize(find.byType(CloudyAskBar)).height];
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      seen.add(tester.getSize(find.byType(CloudyAskBar)).height);
    }
    await tester.pumpAndSettle();
    final tall = tester.getSize(find.byType(CloudyAskBar)).height;
    expect(tall, greaterThan(rest + 4));
    expect(seen.first, lessThan(rest + (tall - rest) / 2));
    expect(seen[5], greaterThan(rest + 0.5), reason: '$seen');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThanOrEqualTo(seen[i - 1] - 0.01));
      expect(seen[i] - seen[i - 1], lessThan((tall - rest) / 4));
    }
  });
}
