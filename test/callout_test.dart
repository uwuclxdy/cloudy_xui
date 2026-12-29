// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A notice's words: every one of them reads on its ground, a screen reader gets
// them once, whole and in order, and only what is wrong, or what the app says,
// speaks up by itself.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart'
    show cloudyCalloutStatus, cloudyCalloutTone;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/tone.dart' show CloudyToneFills;
import 'package:flutter/foundation.dart'
    show AsyncCallback, defaultTargetPlatform;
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

  group('what a reader is told by itself', () {
    testWidgets('a warning and a danger, unless the app says never', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final strip in [false, true]) {
        for (final (variant, page, heard) in [
          (CloudyCalloutVariant.neutral, null, <String>[]),
          (CloudyCalloutVariant.success, null, <String>[]),
          (CloudyCalloutVariant.warning, null, [_text]),
          (CloudyCalloutVariant.danger, null, [_text]),
          (CloudyCalloutVariant.warning, false, <String>[]),
          (CloudyCalloutVariant.danger, false, <String>[]),
        ]) {
          await tester.pumpWidget(_app(const SizedBox.shrink()));
          final said = Announcements(tester, holder: find.byType(MaterialApp));
          await said.show(
            _app(
              CloudyCallout(
                variant: variant,
                pageNotice: page,
                strip: strip,
                body: _text,
                actions: [CloudyButton(label: 'Go', onPressed: () {})],
              ),
            ),
          );
          expect(said.ios, heard, reason: '$variant $page');
          expect(said.android, heard, reason: '$variant $page');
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

    testWidgets('a warning is not read again as a page over it goes, or a '
        'finger or the app scrolls it back; a new one is', (tester) async {
      final handle = tester.ensureSemantics();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget rows({required bool warns}) => _app(
        SizedBox(
          height: 300,
          child: ListView(
            controller: scroll,
            children: [
              if (warns)
                const CloudyCallout(
                  variant: CloudyCalloutVariant.warning,
                  body: _text,
                ),
              const SizedBox(key: Key('rest'), height: 3000),
            ],
          ),
        ),
      );
      late Announcements said;
      late NavigatorState page;
      final list = find.byType(ListView);
      Future<void> push() async => page
          .push(MaterialPageRoute<void>(builder: (context) => const SizedBox()))
          .ignore();
      Future<void> fling(double by) => tester.fling(list, Offset(0, by), 4000);
      Future<void> slide(double to) async => scroll
          .animateTo(
            to,
            duration: const Duration(milliseconds: 200),
            curve: Curves.linear,
          )
          .ignore();
      Future<void> jump(double to) async => scroll.jumpTo(to);
      for (final (name, away, back) in <(String, AsyncCallback, AsyncCallback)>[
        ('a page', push, () async => page.pop()),
        ('a finger', () => fling(-280), () => fling(280)),
        ('a slide', () => slide(2000), () => slide(0)),
        ('a jump', () => jump(2000), () => jump(0)),
      ]) {
        await tester.pumpWidget(_app(const SizedBox.shrink()));
        said = Announcements(tester, holder: find.byType(MaterialApp));
        await said.show(rows(warns: true));
        page = tester.state(find.byType(Navigator));
        await away();
        await said.pump(frames: 120);
        expect(find.text(_text), findsNothing, reason: name);
        for (var i = 0; i < 10 && find.text(_text).evaluate().isEmpty; i++) {
          await back();
          await said.pump(frames: 120);
        }
        expect(find.text(_text), findsOneWidget, reason: name);
        expect(said.ios, [_text], reason: name);
        expect(said.android, [_text], reason: name);
      }

      scroll.jumpTo(2000);
      await said.pump();
      await said.show(rows(warns: false));
      await said.show(rows(warns: true));
      scroll.jumpTo(0);
      await said.pump();
      expect(said.ios, [_text, _text]);
      expect(said.android, [_text, _text]);
      handle.dispose();
    });

    testWidgets(
      'nor when a tab hides it for a while, or a row or another warning comes '
      'over it in a list without keys; one with its words that is new is, and '
      'one that comes into sight',
      (tester) async {
        final handle = tester.ensureSemantics();
        final ios = defaultTargetPlatform == TargetPlatform.iOS;
        CloudyCallout warns(String text) =>
            CloudyCallout(variant: CloudyCalloutVariant.warning, body: text);
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final navigator = GlobalKey<NavigatorState>();
        final tab = ValueNotifier(0);
        final rows = ValueNotifier([warns(_text)] as List<Widget>);
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            theme: buildCloudyTheme(),
            home: const SizedBox(),
          ),
        );
        final said = Announcements(tester, holder: find.byType(MaterialApp));
        Future<void> reads(List<String> news, VoidCallback change) async {
          said.ios.clear();
          said.android.clear();
          change();
          await said.pump();
          expect(ios ? said.ios : said.android, news);
        }

        void push(Widget page) => navigator.currentState!
            .push(MaterialPageRoute<void>(builder: (_) => page))
            .ignore();

        await reads([_text], () {
          push(
            ListenableBuilder(
              listenable: Listenable.merge([tab, rows]),
              builder: (_, _) => IndexedStack(
                index: tab.value,
                children: [
                  ListView(controller: scroll, children: rows.value),
                  const Text('Another tab'),
                ],
              ),
            ),
          );
        });
        await reads([], () => tab.value = 1);
        await reads([], () => tab.value = 0);
        await reads([], () => rows.value = [const Text('A row'), warns(_text)]);
        await reads(['New'], () => rows.value = [warns('New'), warns(_text)]);
        await reads([], () => rows.value = [warns(_text)]);
        await reads([_text], () => rows.value = [warns(_text), warns(_text)]);
        await reads([_text], () => push(ListView(children: [warns(_text)])));
        await reads([], () => navigator.currentState!.pop());
        // Runs that fail, the newest on top: they differ by a figure alone.
        const fine = Text('A run that went well');
        final seven = warns('Run 7 failed');
        final nine = warns('Run 9 failed');
        final ten = warns('Run 10 failed');
        await reads(['Run 7 failed'], () => rows.value = [seven]);
        await reads(['Run 9 failed'], () => rows.value = [nine, fine, seven]);
        await reads([
          'Run 10 failed',
        ], () => rows.value = [ten, nine, fine, seven]);
        await reads([], () => rows.value = [fine, ten, nine, fine, seven]);
        // Another part of the app in its place.
        await reads([_text], () => rows.value = [Center(child: warns(_text))]);
        await reads([], () => rows.value = [const Text('A row')]);
        await reads(
          ios ? [_text] : [],
          () => rows.value = [const SizedBox(height: 700), warns(_text)],
        );
        await reads(
          ios ? [] : [_text],
          () => scroll.jumpTo(scroll.position.maxScrollExtent),
        );
        handle.dispose();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    CloudyCallout notice({String body = 'Reconnecting', String? spinner}) =>
        CloudyCallout(
          title: 'Sync',
          body: body,
          icon: spinner == null ? null : CloudySpinner(semanticLabel: spinner),
          pageNotice: true,
        );

    CloudyCallout broken(String body) => CloudyCallout(
      variant: CloudyCalloutVariant.danger,
      title: 'Sync',
      body: body,
    );

    // Each run: what the page shows one after the other, and what is heard.
    for (final (name, shows, heard) in <(String, List<Widget>, List<String>)>[
      (
        'one whose figures run is read once, one with other words again',
        [
          broken('Trying again in 10 s'),
          broken('Trying again in 9 s'),
          broken('Trying again in 8 s'),
          broken('Gave up'),
        ],
        ['Sync\nTrying again in 10 s', 'Sync\nGave up'],
      ),
      (
        'a region of the app reads it in place of the notice',
        [
          Semantics(
            container: true,
            role: SemanticsRole.alert,
            child: Semantics(
              container: true,
              liveRegion: true,
              child: broken('Gave up'),
            ),
          ),
        ],
        ['Sync\nGave up'],
      ),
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
