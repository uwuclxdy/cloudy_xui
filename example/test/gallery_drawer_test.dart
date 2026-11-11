// The Navigation page's drawer: each admin section it holds opens in the
// page and every way back (the Workspace crumb, the Home tab, the Invite CTA)
// returns to the tabs; the drawer keeps the OS inset on its outer edge in
// either direction; and closing it hands focus back to the Menu button.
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

/// The Menu button's own `Focus`, holding [node].
Finder _menuFocus(FocusNode? node) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CloudyButton && w.semanticLabel == 'Menu',
  ),
  matching: find.byWidgetPredicate((w) => w is Focus && w.focusNode == node),
);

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
        final focus = FocusManager.instance.primaryFocus;
        expect(_menuFocus(focus), findsOneWidget, reason: 'focus on $focus');
      },
    );
  }
}
