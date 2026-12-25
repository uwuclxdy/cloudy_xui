// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The cards somebody decides on: a question open and answered, a request with a
// warning and one that cannot be undone, and the signs written out in a text.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const _question = CloudyQuestion(
  'Which cookie wins?',
  several: true,
  options: [
    CloudyQuestionOption('The newest', id: 1, note: 'Nobody logs in'),
    CloudyQuestionOption('Neither', id: 2),
  ],
);

const _given = [
  CloudyAnswer('Which cookie wins?', options: [1]),
];

Widget _permission(CloudyRiskLevel level) => CloudyPermissionCard(
  id: level,
  icon: const CloudyIcon(CloudyIcons.console),
  title: 'Run a command',
  purpose: 'Run the tests',
  facts: const ['Up to 10 min'],
  body: const CloudyExactText('npm test\nrm a\u{202E}b'),
  risk: CloudyRisk(level, 'It writes to the server.'),
  always: 'npm test ...',
  onAllow: ({required always}) {},
  onDeny: () {},
);

Widget _cards() => SizedBox(
  width: 320,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: CloudySpace.between,
    children: [
      // Refused, so the answer stands picked in the open card.
      CloudyQuestionCard(
        questions: const [_question],
        state: CloudyAskState.refused,
        answers: _given,
        reason: 'The session is busy.',
        onAnswer: (_) {},
      ),
      for (final reopen in [false, true])
        CloudyQuestionCard(
          questions: const [_question],
          state: CloudyAskState.answered,
          answers: _given,
          reopen: reopen,
          onAnswer: (_) {},
        ),
      _permission(CloudyRiskLevel.caution),
      _permission(CloudyRiskLevel.notUndone),
    ],
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    goldenTest(
      'ask ${brightness.name}',
      fileName: 'ask_${brightness.name}',
      builder: () => cloudyScenario(
        name: 'ask',
        brightness: brightness,
        textScaler: TextScaler.noScaling,
        singleGround: true,
        childBuilder: _cards,
      ),
    );
  }
}
