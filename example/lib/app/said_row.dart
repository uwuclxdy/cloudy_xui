// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How each thing in a chat is drawn: the one place where the app's values meet
// the package's parts.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/file_tile.dart';
import 'package:cloudy_xui_example/app/prose.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/step_details.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:material_ui/material_ui.dart';

/// The row of [said]. It listens to what it shows and to nothing else.
class SaidRow extends StatelessWidget {
  /// Constructs the row.
  const SaidRow(
    this.said, {
    required this.session,
    required this.studio,
    super.key,
    this.folded = false,
    this.onFold,
  });

  /// Whether this question waits above the box.
  final bool folded;

  /// Puts the question away.
  final VoidCallback? onFold;

  /// What it shows.
  final Said said;

  /// The session it was said in.
  final Session session;

  /// The app's store.
  final Studio studio;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // A question also shows whether something was said after it.
    listenable: said is Question
        ? Listenable.merge([said, session.said])
        : said,
    builder: (context, _) => switch (said) {
      final Asked asked => CloudyFlightPlace(
        id: asked.id,
        child: CloudyMessage(
          text: asked.text.isEmpty ? null : asked.text,
          state: asked.state,
          reason: asked.refusal,
          onSendAgain: () => studio.sendAgain(session, asked),
          attachments: [for (final file in asked.files) FileTile(file)],
        ),
      ),
      final Told told => CloudyArrivingText(
        arriving: told.arriving,
        child: CloudyProse(
          children: proseOf(
            told.text.substring(0, told.shown),
            // A real app hands it to the browser.
            onLink: (address) => CloudyToast.show(context, title: address),
            arriving: told.arriving,
          ),
        ),
      ),
      final Did did => CloudySteps(
        steps: [
          for (final work in did.work)
            switch (work) {
              Took(:final step) => step,
              final Request request => _step(did, request),
            },
        ],
      ),
      final Question question => CloudyQuestionCard(
        questions: question.questions,
        folded: folded && !question.state.settled,
        onFold: onFold,
        state: question.state,
        answers: question.answers,
        followed: !identical(session.said.last, question),
        onAnswer: (answers) => studio.reply(session, question, answers),
      ),
      final Broke broke => CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: broke.what,
        body: broke.why,
        actions: [
          CloudyButton(
            label: 'Try again',
            icon: CloudyIcons.refresh,
            onPressed: () => studio.retry(session, broke),
          ),
        ],
      ),
      Fresh() => const CloudyChatDivider('New', fresh: true),
    },
  );

  // One value from the question to the last line the command wrote: only its
  // state changes.
  CloudyStep _step(Did did, Request request) => CloudyStep(
    id: request.id,
    kind: CloudyStepKind.command,
    words: request.step == CloudyStepState.running && request.allowed != false
        ? request.runs
        : request.ran,
    state: request.step,
    ask: CloudyStepAsk(
      title: 'Run a command',
      purpose: request.purpose,
      body: CloudyExactText(request.command),
      risk: request.risk,
      judging: request.judging,
      always: request.always,
      state: request.state,
      allowed: request.allowed,
      onAllow: ({required always}) =>
          studio.decide(session, did, request, allowed: true),
      onDeny: () => studio.decide(session, did, request, allowed: false),
    ),
    details: (_) => request.step == CloudyStepState.done
        ? commandLog(request.command, request.output)
        : CloudyExactText(request.command),
  );
}
