// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// In a page that is read from the right a path, a size, a count and a number
// with its unit are read as they were written: turned round, "8 km" says
// nothing and "~/work/shop" names another folder. What is read from the right
// itself still is.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/text_lines.dart';

void main() {
  testWidgets('what is written from the left keeps its order in a page that is '
      'read from the right, and stands on the side of that page', (
    tester,
  ) async {
    const path = '~/work/web-shop/';
    const size = '48 MB (12 %)';
    const way = '8 km';
    const free = '3 of 16 GB.';
    const hebrew = 'שלוש 3';
    // A name in other letters at the start is still its first word.
    const mixed = 'Wi-Fi מוגדר';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: ListView(
              children: [
                const CloudyRow('Folder', note: path),
                const CloudyRow(mixed),
                const CloudyAttachmentTile(name: 'log.txt', note: size),
                const CloudyInfoTable(
                  rows: [
                    CloudyInfoRow.text(key: 'Way', text: way),
                    CloudyInfoRow.text(key: 'Count', text: hebrew),
                  ],
                ),
                const CloudyMeter(label: 'Disk', value: 0.2, valueText: free),
                CloudyQuestionCard(
                  questions: const [
                    CloudyQuestion(
                      'One?',
                      options: [CloudyQuestionOption('a')],
                    ),
                    CloudyQuestion(
                      'Two?',
                      options: [CloudyQuestionOption('b')],
                    ),
                  ],
                  onAnswer: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final words in [path, size, way, free, '1 of 2']) {
      expect(drawnLines(tester, find.text(words)), [words]);
    }
    expect(drawnLines(tester, find.text(hebrew)), ['3 שולש']);
    expect(drawnLines(tester, find.text(mixed)), ['רדגומ Wi-Fi']);
    // The note of a row starts where the row's name does.
    expect(
      tester.getRect(find.text(path)).right,
      moreOrLessEquals(tester.getRect(find.text('Folder')).right, epsilon: 0.5),
    );
  });
}
