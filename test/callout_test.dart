// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A notice's words: every one of them reads on its ground, a screen reader gets
// them once, whole and in order, and only the notice of a page speaks up by
// itself.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart'
    show cloudyCalloutStatus, cloudyCalloutTone;
import 'package:cloudy_xui/src/tone.dart' show CloudyToneFills;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/table_announce.dart' show Announcements;

const String _title = 'Your card expires in 6 days';
const String _text = 'Runs keep going until 7 september, then queue.';

Widget _app(
  Widget child, {
  double width = 360,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(393, 852),
      textScaler: TextScaler.linear(scale),
    ),
    child: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

List<(String, bool)> _heard(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) (node.label, node.flagsCollection.isButton),
];

void main() {
  test('every word clears 4.5:1 and every icon 3:1 on its own block, in a '
      'block too', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final variant in CloudyCalloutVariant.values) {
        for (final nested in [false, true]) {
          final ground = CloudyToneFills.of(
            cloudyCalloutTone(variant),
            p,
            nested: nested,
          ).rest;
          for (final (ink, least) in [
            (p.text, 4.5),
            (p.text2, 4.5),
            (p.text3, 3.0),
            (cloudyCalloutStatus(p, variant), 3.0),
          ]) {
            expect(
              contrastRatio(ink, ground),
              greaterThanOrEqualTo(least),
              reason: '$variant, nested $nested',
            );
          }
        }
      }
    }
  });

  testWidgets('a reader hears the title, the body with its detail, the way out '
      'and the cross, in either direction', (tester) async {
    final handle = tester.ensureSemantics();
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _app(
          CloudyCallout(
            title: ' $_title ',
            body: '$_text\n',
            bodySpan: const TextSpan(text: 'drawn'),
            detail: ' Retry in 3 s ',
            actions: [CloudyButton(label: 'Update card', onPressed: () {})],
            onDismiss: () {},
            dismissLabel: 'Dismiss',
          ),
          direction: direction,
        ),
      );
      expect(_heard(tester), [
        (_title, false),
        ('$_text\nRetry in 3 s', false),
        ('Update card', true),
        ('Dismiss', true),
      ]);
    }
    // A blank line is not read, and neither is a detail with no body.
    await tester.pumpWidget(
      _app(const CloudyCallout(title: _title, body: ' ', detail: 'x')),
    );
    expect(_heard(tester), [(_title, false)]);
    // One with no control joins the text of what holds it.
    await tester.pumpWidget(
      _app(
        MergeSemantics(
          child: Semantics(
            button: true,
            child: const CloudyCallout(title: _title, body: _text),
          ),
        ),
      ),
    );
    expect(_heard(tester), [('$_title\n$_text', true)]);
    handle.dispose();
  });

  group('only the notice of a page announces itself', () {
    testWidgets('an inline one never does', (tester) async {
      final handle = tester.ensureSemantics();
      for (final strip in [false, true]) {
        for (final variant in CloudyCalloutVariant.values) {
          final heard = Announcements(tester, holder: find.byType(View));
          await heard.show(
            _app(
              CloudyCallout(
                variant: variant,
                strip: strip,
                body: _text,
                actions: [CloudyButton(label: 'Go', onPressed: () {})],
              ),
            ),
          );
          expect(heard.ios, isEmpty);
        }
      }
      handle.dispose();
    });

    testWidgets('it is a status, an alert when something is broken', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final (variant, role) in [
        (CloudyCalloutVariant.warning, SemanticsRole.status),
        (CloudyCalloutVariant.danger, SemanticsRole.alert),
      ]) {
        await tester.pumpWidget(
          _app(CloudyCallout(body: _text, variant: variant, pageNotice: true)),
        );
        final node = tester.getSemantics(find.text(_text));
        expect(node.flagsCollection.isLiveRegion, isTrue);
        expect(node.parent!.role, role);
      }
      handle.dispose();
    });

    CloudyCallout notice({String body = 'Reconnecting', String? spinner}) =>
        CloudyCallout(
          title: 'Sync',
          body: body,
          icon: spinner == null ? null : CloudySpinner(semanticLabel: spinner),
          pageNotice: true,
        );

    // Each run: what the page shows one after the other, and what is heard.
    for (final (name, shows, heard) in <(String, List<Widget>, List<String>)>[
      (
        'one post on arrival, a spinner in it included',
        [notice(spinner: 'Retrying')],
        ['Sync\nReconnecting'],
      ),
      (
        'a spinner that comes later posts its own label',
        [notice(), notice(spinner: 'Retrying')],
        ['Sync\nReconnecting', 'Retrying'],
      ),
      (
        'so does one that is relabelled, beside a changed text',
        [
          notice(spinner: 'Retrying'),
          notice(body: 'Still offline', spinner: 'Retrying, attempt 2'),
        ],
        ['Sync\nReconnecting', 'Sync\nStill offline', 'Retrying, attempt 2'],
      ),
      (
        'shown again it posts again',
        [notice(spinner: 'x'), const SizedBox.shrink(), notice(spinner: 'x')],
        ['Sync\nReconnecting', 'Sync\nReconnecting'],
      ),
    ]) {
      testWidgets(name, (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(_app(const SizedBox.shrink()));
        final announced = Announcements(
          tester,
          holder: find.byType(MaterialApp),
        );
        for (final show in shows) {
          await announced.show(_app(show));
        }
        expect(announced.ios, heard);
        expect(announced.android, heard);
        handle.dispose();
      });
    }
  });

  group('a strip', () {
    CloudyCallout strip({
      String? title,
      VoidCallback? onDismiss,
      bool bleed = false,
    }) => CloudyCallout(
      strip: true,
      body: 'Could not check for missed messages',
      title: title,
      onDismiss: onDismiss,
      dismissLabel: 'Dismiss',
      bleed: bleed,
      actions: [CloudyButton(label: 'Retry', onPressed: () {})],
    );

    testWidgets('reports what it refuses once, and draws without it', (
      tester,
    ) async {
      final errors = <String>[];
      final prior = FlutterError.onError;
      FlutterError.onError = (details) => errors.add('${details.exception}');
      try {
        await tester.pumpWidget(_app(strip(title: _title)));
        await tester.pumpWidget(_app(strip(title: _title)));
        await tester.pumpWidget(
          _app(strip(title: _title, onDismiss: () {}, bleed: true)),
        );
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = prior;
      }
      expect(errors, hasLength(2));
      expect(errors.first, contains('refuses title.'));
      expect(errors.last, contains('refuses title, onDismiss, bleed.'));
      expect(find.text(_title), findsNothing);
      expect(find.byKey(const ValueKey('cloudyCalloutClose')), findsNothing);
    });
  });
}
