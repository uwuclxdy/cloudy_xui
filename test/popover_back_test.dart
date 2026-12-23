// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The claim an open animated CloudyPopover holds on Android back
// (lib/src/panel_back.dart, the drawn panels' claim): a back, a committed
// predictive back and an Escape's maybePop close it with its exit and keep
// the page, and the next pop pops the page. The pops that go elsewhere (a
// route pushed over the page, a platform without the claim), the report a
// pop with a plain controller earns, and the reader actions the claim lets
// through.
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/pose.dart';

const _start = {'opacity': 0.0, 'dy': -4.0, 'scale': 0.98};
const _rest = {'opacity': 1.0, 'dy': 0.0, 'scale': 1.0};

const _cut =
    'CloudyPopover hidden in the frame its portal hid.\n'
    'OverlayPortalController.hide() unmounts the overlay child at once, so '
    "the popover's exit never plays: give its OverlayPortal a "
    'CloudyPopoverController, whose hide() plays the exit before it hides.';

final GlobalKey<NavigatorState> _nav = GlobalKey();
final Finder _page = find.byKey(const ValueKey('page'));
final Finder _panelOpacity = find.byKey(const ValueKey('cloudyPanelOpacity'));

Finder _part(String key) => find.descendant(
  of: find.byType(CloudyPopover),
  matching: find.byKey(ValueKey(key)),
);

Map<String, double> _pose(WidgetTester tester) {
  expect(_panelOpacity, findsOneWidget);
  return {
    'opacity': tester.widget<Opacity>(_panelOpacity).opacity,
    'dy': tester
        .widget<Transform>(_part('cloudyPanelTranslate'))
        .transform
        .getTranslation()
        .y,
    'scale': tester
        .widget<Transform>(_part('cloudyPanelScale'))
        .transform
        .storage[0],
  };
}

ModalRoute<Object?> _route(WidgetTester tester) =>
    ModalRoute.of(tester.element(_page))!;

/// The popover's page: pushed over the home's, holding the portal and its
/// toggle. [plain] gives the portal a plain controller, whose hide cuts.
class _Page extends StatefulWidget {
  // A private class keeps the constructor's name, as every test rig's does.
  // ignore: unnecessary_type_name_in_constructor
  const _Page({required this.plain, this.reader = false});

  final bool plain;
  final bool reader;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final OverlayPortalController _portal = widget.plain
      ? OverlayPortalController()
      : CloudyPopoverController();

  void _toggle() => setState(_portal.toggle);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('page'),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(onPressed: _toggle, child: const Text('Toggle')),
            OverlayPortal(
              controller: _portal,
              overlayChildBuilder: (context) => Positioned(
                left: 16,
                top: 64,
                width: 200,
                child: CloudyPopover(
                  child: widget.reader
                      ? GestureDetector(
                          key: const ValueKey('popover-inside'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () {},
                          child: const SizedBox(height: 80),
                        )
                      : const SizedBox(height: 80),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _app({bool plain = false, bool reader = false}) => MaterialApp(
  navigatorKey: _nav,
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: Builder(
    builder: (context) => Scaffold(
      key: const ValueKey('home'),
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _Page(plain: plain, reader: reader),
            ),
          ),
          child: const Text('Open'),
        ),
      ),
    ),
  ),
);

void _readerAction(
  WidgetTester tester,
  SemanticsNode node,
  ui.SemanticsAction action,
) {
  tester.binding.platformDispatcher.onSemanticsActionEvent!(
    ui.SemanticsActionEvent(
      type: action,
      viewId: tester.view.viewId,
      nodeId: node.id,
    ),
  );
}

Future<void> _mount(WidgetTester tester, {bool plain = false}) async {
  await tester.pumpWidget(_app(plain: plain));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  expect(_page, findsOneWidget);
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Toggle'));
  await tester.pumpAndSettle();
  expect(_panelOpacity, findsOneWidget);
}

Future<void> _expectExit(WidgetTester tester) async {
  await tester.pump();
  expectSamePose(_pose(tester), _rest, when: 'on the first tick of the exit');
  await expectPoseRun(
    tester,
    () => _pose(tester),
    from: _rest,
    to: _start,
    share: exitShare,
    phase: 'exit',
  );
  await tester.pumpAndSettle();
  expect(find.byType(CloudyPopover), findsNothing);
  expect(_page, findsOneWidget, reason: 'the page stayed');
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a back closes the popover with its exit and keeps the page; '
      'the next back pops the page', (tester) async {
    await _mount(tester);
    await _open(tester);
    expect(_route(tester).willHandlePopInternally, isTrue);
    await tester.binding.handlePopRoute();
    await _expectExit(tester);
    expect(_route(tester).willHandlePopInternally, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_page, findsNothing, reason: 'the next back pops the page');
    expect(tester.takeException(), isNull);
  });

  testWidgets("an Escape's maybePop closes it first and keeps the page; "
      'the next one pops the page', (tester) async {
    await _mount(tester);
    await _open(tester);
    expect(await _nav.currentState!.maybePop(), isTrue);
    await _expectExit(tester);
    expect(await _nav.currentState!.maybePop(), isTrue);
    await tester.pumpAndSettle();
    expect(_page, findsNothing, reason: 'the next maybePop pops the page');
    expect(tester.takeException(), isNull);
  });

  testWidgets("an app's own pop closes it first (a timer's pop)", (
    tester,
  ) async {
    await _mount(tester);
    await _open(tester);
    _nav.currentState!.pop();
    await _expectExit(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pop with a plain controller closes it first and reports '
      'the cut', (tester) async {
    await _mount(tester, plain: true);
    await _open(tester);
    expect(_route(tester).willHandlePopInternally, isTrue);
    _nav.currentState!.pop();
    await tester.pump();
    expect(find.byType(CloudyPopover), findsNothing, reason: 'the cut');
    expect(_page, findsOneWidget, reason: 'the entry took the pop');
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(error.toString(), _cut);
  });

  testWidgets('a route pushed over the page takes the claim off it', (
    tester,
  ) async {
    await _mount(tester);
    await _open(tester);
    // The route object read once: covered by the next push, the page is
    // offstage to the finders.
    final route = _route(tester);
    expect(route.willHandlePopInternally, isTrue);
    _nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(key: ValueKey('third')),
      ),
    );
    await tester.pumpAndSettle();
    expect(route.willHandlePopInternally, isFalse);
    // Covered, the page and its overlay child are offstage to the finders.
    expect(
      find.byKey(const ValueKey('cloudyPanelOpacity'), skipOffstage: false),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('third')), findsNothing);
    expect(route.willHandlePopInternally, isTrue);
    expect(_panelOpacity, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_panelOpacity, findsNothing);
    expect(_page, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a platform without the claim a pop takes the popover '
      'with no report', (tester) async {
    // The override resets inside the body: the binding's foundation-variable
    // invariant runs before the tear-downs.
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await _mount(tester, plain: true);
      await _open(tester);
      expect(_route(tester).willHandlePopInternally, isFalse);
      _nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(_page, findsNothing, reason: 'the page popped');
      expect(find.byType(CloudyPopover), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets("a screen reader's action inside the popover runs it and "
      'leaves it open', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(reader: true));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await _open(tester);
    expect(_route(tester).willHandlePopInternally, isTrue);
    _readerAction(
      tester,
      tester.getSemantics(find.byKey(const ValueKey('popover-inside'))),
      ui.SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(_panelOpacity, findsOneWidget, reason: 'the popover stayed open');
    expect(_route(tester).willHandlePopInternally, isTrue);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
