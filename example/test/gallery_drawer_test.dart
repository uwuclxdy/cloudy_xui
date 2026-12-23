// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The Navigation page's drawer: each admin section it holds opens in the
// page and every way back (the Workspace crumb, the Home tab, the Invite CTA)
// returns to the tabs; the drawer keeps the OS inset on its outer edge in
// either direction; closing it hands focus back to the Menu button; and
// every page's Menu is the scaffold's own button at the top bar's start,
// with no top-bar back on a phone.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openNavigation(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
  final entry = find.byKey(const ValueKey(('galleryEntry', 'navigation')));
  await tester.scrollUntilVisible(entry, 200);
  await tester.tap(entry);
  await _settle(tester);
}

Future<void> _pick(WidgetTester tester, String section) async {
  await tester.tap(find.bySemanticsLabel('Menu'));
  await _settle(tester);
  await tester.tap(
    find.descendant(
      of: find.byType(CloudyNavRail),
      matching: find.text(section),
    ),
  );
  await _settle(tester);
}

String _trailEnd(WidgetTester tester) =>
    tester.widget<CloudyBreadcrumb>(find.byType(CloudyBreadcrumb)).items.last;

final Finder _menu = find.byWidgetPredicate(
  (w) => w is CloudyButton && w.semanticLabel == 'Menu',
);

/// The family pages, in home order.
const _pages = [
  'data',
  'forms',
  'navigation',
  'content',
  'surfaces',
  'foundations',
];

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  for (final (section, content) in [
    ('Settings', find.byType(CloudySettingsCard)),
    ('Billing', find.byType(CloudyInfoTable)),
    (
      'Audit log',
      find.textContaining('revoked the CI deploy key', findRichText: true),
    ),
  ]) {
    testWidgets('$section opens in the page and every way back returns to '
        'the tabs', (tester) async {
      await _openNavigation(tester);
      for (final (way, back) in [
        (
          'the Workspace crumb',
          () async {
            await tester.tap(
              find.descendant(
                of: find.byType(CloudyBreadcrumb),
                matching: find.text('Workspace'),
              ),
            );
          },
        ),
        (
          'the Home tab',
          () async {
            await tester.tap(
              find.descendant(
                of: find.byType(CloudyTabBar),
                matching: find.text('Home'),
              ),
            );
          },
        ),
        (
          'the Invite CTA',
          () async {
            await tester.tap(find.bySemanticsLabel('Invite'));
          },
        ),
      ]) {
        await _pick(tester, section);
        expect(find.byType(CloudyNavRail), findsNothing, reason: 'closed');
        expect(find.byType(CloudyTabs), findsNothing, reason: section);
        expect(_trailEnd(tester), section);
        expect(content, findsOneWidget, reason: section);

        await back();
        await _settle(tester);
        expect(find.byType(CloudyTabs), findsOneWidget, reason: way);
        expect(content, findsNothing, reason: way);
        expect(
          _trailEnd(tester),
          way == 'the Invite CTA' ? 'Invites' : 'Members',
          reason: way,
        );
      }
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('in ${direction.name} the drawer pads its outer edge only', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(left: 30, right: 40);
      addTearDown(tester.view.reset);
      const column = ValueKey('drawerColumn');
      await tester.pumpWidget(
        CloudyThemeBuilder(
          brightness: Brightness.dark,
          builder: (context, theme) => MaterialApp(
            theme: theme,
            builder: (context, child) => Directionality(
              textDirection: direction,
              child: CloudyToastStack(child: child!),
            ),
            home: GalleryTheme(
              dark: true,
              onToggle: () {},
              child: const GalleryPage(
                title: 'Drawer',
                drawer: SizedBox.expand(key: column),
                children: [],
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(find.bySemanticsLabel('Menu'));
      await _settle(tester);
      final rect = tester.getRect(find.byKey(column));
      if (direction == TextDirection.ltr) {
        expect((rect.left, rect.right), (30.0, 252.0));
      } else {
        expect((rect.left, rect.right), (800.0 - 252, 800.0 - 40));
      }
    });
  }

  for (final (way, close) in [
    (
      'Escape',
      (WidgetTester tester) async {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      },
    ),
    (
      'the scrim',
      (WidgetTester tester) async {
        await tester.tapAt(const Offset(1000, 450));
      },
    ),
    (
      'a pick',
      (WidgetTester tester) async {
        await tester.tap(
          find.descendant(
            of: find.byType(CloudyNavRail),
            matching: find.text('Billing'),
          ),
        );
      },
    ),
  ]) {
    testWidgets(
      'closing the drawer by $way hands focus back to the Menu '
      'button',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        await _openNavigation(tester);
        await tester.tap(find.bySemanticsLabel('Menu'));
        await _settle(tester);
        expect(find.byType(CloudyNavRail), findsOneWidget);

        await close(tester);
        await _settle(tester);
        expect(find.byType(CloudyNavRail), findsNothing, reason: 'closed');
        // The scaffold's own menu button, on the node it hands it.
        final menu = tester.widget<CloudyButton>(_menu).focusNode;
        expect(menu, isNotNull, reason: "the scaffold's menu");
        expect(FocusManager.instance.primaryFocus, menu);
      },
    );
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      "on ${platform.name} every family page's Menu leads the top bar, "
      'never among its actions, and no page shows a top-bar back',
      variant: TargetPlatformVariant.only(platform),
      (tester) async {
        tester.view.physicalSize = const Size(1290, 2796);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const GalleryApp());
        await _settle(tester);
        expect(find.bySemanticsLabel('Back'), findsNothing, reason: 'home');
        var drawers = 0;
        for (final page in _pages) {
          final entry = find.byKey(ValueKey(('galleryEntry', page)));
          await tester.scrollUntilVisible(entry, 200);
          await tester.tap(entry);
          await _settle(tester);
          // The page's own scaffold is the outermost; a sample may hold one.
          final scaffold = tester.widget<CloudyScaffold>(
            find.byType(CloudyScaffold).first,
          );
          final bar = scaffold.topBar!;
          expect(
            bar.actions.map((a) => a.label),
            isNot(contains('Menu')),
            reason: '$page actions',
          );
          expect(find.bySemanticsLabel('Back'), findsNothing, reason: page);
          if (scaffold.drawer != null) {
            drawers++;
            final title = tester.getRect(
              find.descendant(
                of: find.byWidget(bar),
                matching: find.text(bar.title!),
              ),
            );
            expect(
              tester.getRect(_menu).right,
              lessThan(title.left),
              reason: '$page menu leads',
            );
          } else {
            expect(_menu, findsNothing, reason: page);
          }
          // An open popover claims the first pop; the next pops the page.
          for (var pops = 0; pops < 2 && entry.evaluate().isEmpty; pops++) {
            tester.state<NavigatorState>(find.byType(Navigator).first).pop();
            await _settle(tester);
          }
          expect(entry, findsOneWidget, reason: 'back home from $page');
        }
        expect(drawers, greaterThan(0), reason: 'some page has a drawer');
      },
    );
  }
}
