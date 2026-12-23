// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The prose render's document: an h1, a paragraph with inline code and a
// bold run, an h2 over a bullet list, an h3 over a numbered list, a code
// block, an h4 over a data table, and a quote; both brightnesses, both text
// scales, on the page and card grounds, at the 359 width of a 393 phone.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const String _script = r'''
while :; do
  rg -q "$pat" "$file" && break
  sleep 1
done''';

CloudyProseParagraph _p(String text) =>
    CloudyProseParagraph(TextSpan(text: text));

Widget _document() => SizedBox(
  width: 359,
  child: Builder(
    builder: (context) => CloudyProse(
      children: [
        const CloudyProseHeading(level: 1, text: 'Why the poller spins'),
        CloudyProseParagraph(
          TextSpan(
            children: [
              const TextSpan(text: 'The loop reads '),
              CloudyProse.code(r'$?'),
              const TextSpan(text: ' after the body, so the '),
              TextSpan(
                text: 'first',
                style: TextStyle(
                  fontWeight: CloudyType.w600,
                  color: CloudyTokens.of(context).palette.text,
                ),
              ),
              const TextSpan(text: ' zero exit still runs one more pass.'),
            ],
          ),
        ),
        const CloudyProseHeading(
          level: 2,
          text: 'The exit status is read too late',
        ),
        CloudyProseList(
          items: [
            _p('read the status in the command'),
            _p('break before the sleep, not after it'),
          ],
        ),
        const CloudyProseHeading(level: 3, text: 'The fix'),
        CloudyProseList(
          ordered: true,
          items: [
            _p('capture the status into a variable'),
            _p('break when it is zero'),
            _p('sleep only on a non-zero status'),
          ],
        ),
        CloudyCodeBlock(
          code: _script,
          fileName: 'watch.sh',
          language: 'bash',
          onCopy: () {},
        ),
        const CloudyProseHeading(level: 4, text: 'What each read returns'),
        const CloudyDataTable(
          columns: [
            CloudyTableColumn(label: 'Check'),
            CloudyTableColumn(label: 'Result'),
          ],
          rows: [
            CloudyTableRow(
              key: 'rc',
              cells: [Text('rc after rg'), Text('1 until the mark lands')],
            ),
          ],
        ),
        CloudyProseQuote(child: _p('Read the status where it is set.')),
      ],
    ),
  ),
);

void main() {
  goldenTest(
    'prose',
    fileName: 'prose',
    builder: () => GoldenTestGroup(
      children: cloudyCorners(
        namePrefix: 'prose',
        platform: TargetPlatform.android,
        childBuilder: _document,
      ),
    ),
  );
}
