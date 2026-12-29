// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyModal through showCloudyModal: how wide it is and where it stands, a
// body too long for the screen, its answers on one line or on one each, the
// route's value, a tap beside it, Escape and back, focus back to the opener,
// its name for a screen reader and its surface per platform. How it moves is
// in overlay_move_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const ValueKey<String> _panel = ValueKey('cloudyModalPanel');

void _window(WidgetTester tester, Size size) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
}

/// What the opened modal resolved to, once it did.
class _Result {
  bool done = false;
  Object? value;
}

/// An app whose one button opens [modal]; [opener] takes the button's focus.
Widget _app({
  required _Result result,
  required WidgetBuilder modal,
  bool barrierDismissible = true,
  bool reduceMotion = false,
  FocusNode? opener,
  Brightness brightness = Brightness.dark,
  TargetPlatform? platform,
}) {
  final theme = buildCloudyTheme(brightness: brightness);
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Align(
        alignment: Alignment.topLeft,
        child: CloudyButton(
          label: 'Open',
          focusNode: opener,
          onPressed: () async {
            final value = await showCloudyModal<Object>(
              context: context,
              barrierDismissible: barrierDismissible,
              builder: modal,
            );
            result
              ..done = true
              ..value = value;
          },
        ),
      ),
    ),
  );
}

/// A modal with a head, a short body and two actions popping 'no' / 'yes'.
Widget _dialog(BuildContext context) => CloudyModal(
  head: const Text('Discard changes?', key: ValueKey('head')),
  body: const Text('Your edits will be lost.', key: ValueKey('body')),
  actions: [
    CloudyButton(
      key: const ValueKey('no'),
      label: 'Cancel',
      variant: CloudyButtonVariant.secondary,
      onPressed: () => Navigator.pop(context, 'no'),
    ),
    CloudyButton(
      key: const ValueKey('yes'),
      label: 'Discard',
      variant: CloudyButtonVariant.danger,
      onPressed: () => Navigator.pop(context, 'yes'),
    ),
  ],
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

/// Puts a local history entry on the modal's route once mounted, as a drawer
/// or an inline search inside the content would.
class _LocalEntry extends StatefulWidget {
  const new({required this.log, required this.child});

  final List<String> log;
  final Widget child;

  @override
  State<_LocalEntry> createState() => _LocalEntryState();
}

class _LocalEntryState extends State<_LocalEntry> {
  bool _added = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_added) return;
    _added = true;
    ModalRoute.of(context)!.addLocalHistoryEntry(
      LocalHistoryEntry(onRemove: () => widget.log.add('entry removed')),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('size', () {
    // By hand: 390 - 2 * 8 = 374 wide; at 1280 the page's column of 568 less
    // 8 on each side, 552, and at the edge, where the button is.
    for (final (window, width, inset) in [
      (const Size(390, 844), 374.0, 8.0),
      (const Size(1280, 800), 552.0, 8.0),
    ]) {
      testWidgets('at ${window.width.toInt()}px it is $width wide, over what '
          'opened it', (tester) async {
        _window(tester, window);
        await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
        await _open(tester);
        final panel = tester.getRect(find.byKey(_panel));
        expect((panel.left, panel.width, panel.top), (inset, width, 8));
      });
    }

    testWidgets('a body too long for the screen scrolls between the title and '
        'the answers', (tester) async {
      _window(tester, const Size(402, 874));
      tester.view
        ..padding = const FakeViewPadding(top: 62, bottom: 34)
        ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
      await tester.pumpWidget(
        _app(
          result: _Result(),
          modal: (context) => CloudyModal(
            head: const Text('Terms'),
            body: Column(
              children: [for (var i = 0; i < 90; i++) Text('Clause $i')],
            ),
            actions: [CloudyButton(label: 'Agree', onPressed: () {})],
          ),
        ),
      );
      await _open(tester);
      // Clear of the status bar and the gesture bar by 8.
      expect(
        tester.getRect(find.byKey(_panel)),
        const Rect.fromLTRB(8, 70, 394, 832),
      );
      expect(find.text('Agree').hitTestable(), findsOneWidget);
      await tester.drag(find.text('Clause 5'), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(find.text('Terms').hitTestable(), findsOneWidget);
      expect(find.text('Clause 1').hitTestable(), findsNothing);
    });

    testWidgets('the last answer takes what the first leaves of the line; in '
        'large text it stands on one of its own, over the first', (
      tester,
    ) async {
      _window(tester, const Size(360, 740));
      Rect at(String key) => tester.getRect(find.byKey(ValueKey(key)));
      await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
      await _open(tester);
      // By hand: 360 less 8 to the screen's edge and 6 to the card's, twice.
      expect((at('no').left, at('yes').right), (14, 346));
      expect(at('yes').left, at('no').right + 6);
      expect(at('no').top, at('yes').top);
      expect(at('no').width, lessThan(100));
      tester.platformDispatcher.textScaleFactorTestValue = 3.2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      for (final key in ['no', 'yes']) {
        expect((at(key).left, at(key).right), (14, 346));
      }
      expect(at('no').top, at('yes').bottom + 6);
    });
  });

  group('the route', () {
    testWidgets('resolves to the value an action pops', (tester) async {
      final result = _Result();
      await tester.pumpWidget(_app(result: result, modal: _dialog));
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('yes')));
      await tester.pumpAndSettle();
      expect(result.done, isTrue);
      expect(result.value, 'yes');
      expect(find.byType(CloudyModal), findsNothing);
    });

    for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
      ('a scrim tap', (t) => t.tapAt(const Offset(4, 400))),
      ('Escape', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
    ]) {
      testWidgets('$name closes it with null', (tester) async {
        final result = _Result();
        await tester.pumpWidget(_app(result: result, modal: _dialog));
        await _open(tester);
        await close(tester);
        await tester.pumpAndSettle();
        expect(result.done, isTrue);
        expect(result.value, isNull);
        expect(find.byType(CloudyModal), findsNothing);
      });

      testWidgets('$name leaves a non-dismissible modal open', (tester) async {
        final result = _Result();
        await tester.pumpWidget(
          _app(result: result, modal: _dialog, barrierDismissible: false),
        );
        await _open(tester);
        await close(tester);
        await tester.pumpAndSettle();
        expect(result.done, isFalse);
        expect(find.byType(CloudyModal), findsOneWidget);
      });
    }

    testWidgets('system back closes it', (tester) async {
      final result = _Result();
      await tester.pumpWidget(_app(result: result, modal: _dialog));
      await _open(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(result.done, isTrue);
      expect(find.byType(CloudyModal), findsNothing);
    });

    for (final platform in const [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.linux,
    ]) {
      testWidgets('${platform.name}: system back leaves a non-dismissible '
          'modal open', (tester) async {
        final result = _Result();
        await tester.pumpWidget(
          _app(
            result: result,
            modal: _dialog,
            barrierDismissible: false,
            platform: platform,
          ),
        );
        await _open(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(result.done, isFalse);
        expect(find.byType(CloudyModal), findsOneWidget);
      });
    }

    testWidgets('system back still removes a local history entry inside a '
        'non-dismissible modal, leaving the modal open', (tester) async {
      final result = _Result();
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          result: result,
          modal: (context) => _LocalEntry(log: log, child: _dialog(context)),
          barrierDismissible: false,
        ),
      );
      await _open(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(log, ['entry removed']);
      expect(result.done, isFalse);
      expect(find.byType(CloudyModal), findsOneWidget);
    });

    testWidgets('focus moves into the dialog and back to the opener', (
      tester,
    ) async {
      final opener = FocusNode();
      addTearDown(opener.dispose);
      await tester.pumpWidget(
        _app(result: _Result(), modal: _dialog, opener: opener),
      );
      opener.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsOneWidget);
      expect(opener.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(opener.hasFocus, isTrue);
    });
  });

  group('surface', () {
    testWidgets("iOS glass: one static pane at Apple's own alert corner, 34", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
      await _open(tester);
      expect(glassViews, findsOneWidget);
      final pane = (native.setPanes.last['panes']! as List).single as Map;
      expect(pane['shape'], 'radius');
      expect(pane['radius'], 34.0);
      expect(pane['interactive'], isFalse);
      final clip = tester.widget<ClipRRect>(
        find.ancestor(
          of: find.byKey(const ValueKey('body')),
          matching: find.byType(ClipRRect),
        ),
      );
      expect(clip.borderRadius, BorderRadius.circular(34));
      expect(find.byType(BackdropFilter), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    for (final brightness in Brightness.values) {
      testWidgets(
        'tonal ${brightness.name}: one tone with no line and no shadow, the '
        'content clipped to its corners',
        (tester) async {
          GlassNative(tester).install();
          await tester.pumpWidget(
            _app(result: _Result(), modal: _dialog, brightness: brightness),
          );
          await _open(tester);
          final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
          expect(find.byType(UiKitView), findsNothing);
          final decoration =
              tester
                      .widget<DecoratedBox>(
                        find
                            .descendant(
                              of: find.byType(CloudyGlassPane),
                              matching: find.byType(DecoratedBox),
                            )
                            .first,
                      )
                      .decoration
                  as BoxDecoration;
          expect(decoration.color, p.surface1);
          expect(
            decoration.borderRadius,
            const BorderRadius.all(Radius.circular(20)),
          );
          expect(decoration.boxShadow, isNull);
          expect(decoration.border, isNull);
          final clip = tester.widget<ClipRRect>(
            find.ancestor(
              of: find.byKey(const ValueKey('body')),
              matching: find.byType(ClipRRect),
            ),
          );
          expect(
            clip.borderRadius,
            const BorderRadius.all(Radius.circular(20)),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );
    }
  });

  // The SDK's split (`AlertDialog`): off Apple's platforms the dialog label
  // names the route; on iOS and macOS no route label, the head names it.
  for (final (platform, apple) in [
    (TargetPlatform.android, false),
    (TargetPlatform.iOS, true),
    (TargetPlatform.macOS, true),
  ]) {
    testWidgets('the route is named as Material names a dialog '
        '(${platform.name})', (tester) async {
      final native = apple ? (GlassNative(tester)..install()) : null;
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
      if (platform == TargetPlatform.iOS) {
        // On iOS 26+ the opener is Apple's button, pressed from native.
        await tester.pumpAndSettle();
        await native!.barEvent('cloudy_xui/control', 'pressed');
        await tester.pumpAndSettle();
      } else {
        await _open(tester);
      }
      expect(
        tester.getSemantics(find.byKey(_panel)),
        apple
            ? isSemantics(label: '', scopesRoute: true, namesRoute: false)
            : isSemantics(label: 'Dialog', scopesRoute: true, namesRoute: true),
      );
      expect(
        tester.getSemantics(find.byKey(const ValueKey('head'))),
        isSemantics(
          label: 'Discard changes?',
          isHeader: true,
          namesRoute: apple,
        ),
      );
      semantics.dispose();
    }, variant: TargetPlatformVariant.only(platform));
  }
}
