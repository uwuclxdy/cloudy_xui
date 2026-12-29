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
}
