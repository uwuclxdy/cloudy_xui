// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyModal through showCloudyModal (components.css "---- Modal ----"):
// min(560, window - 32) wide and centred at every width, capped at 92% of
// the window with the body scrolling, the head / body / actions paddings and
// hairlines, the title's type, the route's value, scrim tap, Escape and back,
// focus back to the opener, `popover-in` / `popover-out` over --dur-near with
// the exit at 0.6x, reduced motion, the scrim fading on its colour, and the
// surface per platform: Apple's alert corner on iOS glass, --r-2 off glass.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const ValueKey<String> _panel = ValueKey('cloudyModalPanel');
const ValueKey<String> _scrim = ValueKey('cloudyScrim');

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

Opacity _opacity(WidgetTester tester) =>
    tester.widget<Opacity>(find.byKey(const ValueKey('cloudyPanelOpacity')));

Offset _translate(WidgetTester tester) {
  final m = tester
      .widget<Transform>(find.byKey(const ValueKey('cloudyPanelTranslate')))
      .transform;
  return Offset(m.storage[12], m.storage[13]);
}

double _scale(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(const ValueKey('cloudyPanelScale')))
    .transform
    .storage[0];

Color _scrimColor(WidgetTester tester) =>
    tester.widget<ColoredBox>(find.byKey(_scrim)).color;

/// A route whose delegated transition wraps the route under it, as
/// `CupertinoSheetRoute` does; it passes the child through unchanged.
class _DelegatingRoute extends PopupRoute<Object> {
  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (context, animation, secondaryAnimation, allowSnapshotting, child) =>
          Padding(padding: EdgeInsets.zero, child: child);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => const SizedBox.square(dimension: 10);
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
    // By hand: 390 - 2 * 16 = 358 wide, 16 in from each side; at 1280 the
    // 560 cap holds, (1280 - 560) / 2 = 360 in from each side.
    for (final (window, width, inset) in [
      (const Size(390, 844), 358.0, 16.0),
      (const Size(1280, 800), 560.0, 360.0),
    ]) {
      testWidgets('at ${window.width.toInt()}px the panel is $width wide, '
          'centred', (tester) async {
        _window(tester, window);
        await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
        await _open(tester);
        final panel = tester.getRect(find.byKey(_panel));
        expect(panel.width, width);
        expect(panel.left, inset);
        expect(window.width - panel.right, inset);
        // Centred on the vertical too: equal space above and below.
        expect(panel.top, window.height - panel.bottom);
      });
    }

    testWidgets('a tall body caps the panel at 92% of the window and '
        'scrolls', (tester) async {
      _window(tester, const Size(390, 800));
      await tester.pumpWidget(
        _app(
          result: _Result(),
          modal: (context) => CloudyModal(
            head: const Text('Terms'),
            body: Column(
              children: [for (var i = 0; i < 60; i++) Text('Clause $i')],
            ),
          ),
        ),
      );
      await _open(tester);
      // By hand: 0.92 * 800 = 736.
      expect(tester.getSize(find.byKey(_panel)).height, 736);
      final body = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey('cloudyModalBody')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(body.position.maxScrollExtent, greaterThan(0));
      await tester.drag(
        find.byKey(const ValueKey('cloudyModalBody')),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(body.position.pixels, greaterThan(0));
    });
  });

  testWidgets('head 16/20 over a line-soft hairline, body 20, actions 16/20 '
      'under one, end-aligned 8 apart', (tester) async {
    _window(tester, const Size(1280, 800));
    await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
    await _open(tester);
    final panel = tester.getRect(find.byKey(_panel));
    final head = tester.getRect(find.byKey(const ValueKey('cloudyModalHead')));
    final title = tester.getRect(find.byKey(const ValueKey('head')));
    final body = tester.getRect(find.byKey(const ValueKey('body')));
    final actions = tester.getRect(
      find.byKey(const ValueKey('cloudyModalActions')),
    );
    final no = tester.getRect(find.byKey(const ValueKey('no')));
    final yes = tester.getRect(find.byKey(const ValueKey('yes')));

    expect(title.left - panel.left, 20);
    expect(title.top - head.top, 16);
    // 16 of padding, then the 1px hairline below it.
    expect(head.bottom - title.bottom, 17);
    expect(body.left - panel.left, 20);
    expect(body.top - head.bottom, 20);
    expect(actions.top - body.bottom, 20);
    // The 1px hairline, then 16 of padding.
    expect(no.top - actions.top, 17);
    expect(actions.bottom - no.bottom, 16);
    expect(panel.right - yes.right, 20);
    expect(yes.left - no.right, 8);
    expect(actions.bottom, panel.bottom);

    const p = cloudyMocha;
    final headBox = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyModalHead')),
    );
    expect(
      headBox.decoration,
      BoxDecoration(
        border: Border(bottom: BorderSide(color: p.lineSoft)),
      ),
    );
    final actionsBox = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyModalActions')),
    );
    expect(
      actionsBox.decoration,
      BoxDecoration(
        border: Border(top: BorderSide(color: p.lineSoft)),
      ),
    );
  });

  testWidgets('the title is .modal-title: 600, 16px, line height 1.3, text', (
    tester,
  ) async {
    await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
    await _open(tester);
    final style = tester
        .widget<RichText>(
          find.descendant(
            of: find.byKey(const ValueKey('head')),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect(style.fontSize, 16);
    expect(style.fontWeight, FontWeight.w600);
    expect(style.height, 1.3);
    expect(style.color, cloudyMocha.text);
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

  group('motion', () {
    testWidgets('popover-in arrives from 4px up at 0.98, transparent, and '
        'lands over --dur-near (180ms)', (tester) async {
      await tester.pumpWidget(
        _app(result: _Result(), modal: _dialog, platform: TargetPlatform.linux),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      Map<String, double> pose() => {
        'opacity': _opacity(tester).opacity,
        'dy': _translate(tester).dy,
        'scale': _scale(tester),
      };
      const start = <String, double>{'opacity': 0, 'dy': -4, 'scale': 0.98};
      const rest = <String, double>{'opacity': 1, 'dy': 0, 'scale': 1};
      expectSamePose(pose(), start, when: 'on the first frame');
      final first = tester.getCenter(find.byKey(_panel));
      await expectPoseRun(
        tester,
        pose,
        from: start,
        to: rest,
        share: entranceShare(TargetPlatform.linux),
        phase: 'entrance',
      );
      await tester.pump(const Duration(milliseconds: 73));
      expectSamePose(pose(), rest, when: 'at 180ms');
      await tester.pumpAndSettle();
      expectSamePose(pose(), rest, when: 'settled');
      // The shrink sits about the panel's centre, the web's default origin.
      expect(tester.getCenter(find.byKey(_panel)) - first, const Offset(0, 4));
    });

    // The one path that plays the panel's fade on a share of the push: Android
    // lengthens the push past --dur-near, and reduced motion keeps the web's
    // clock whatever the spring would have run.
    testWidgets('android: reduced motion turned on 100ms into a push lands the '
        'panel at 180ms', (tester) async {
      Widget app({required bool reduceMotion}) => _app(
        result: _Result(),
        modal: _dialog,
        platform: TargetPlatform.android,
        reduceMotion: reduceMotion,
      );
      await tester.pumpWidget(app(reduceMotion: false));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(app(reduceMotion: true));
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        _opacity(tester).opacity,
        closeTo(webStandard.transform(140 / 180), 1e-6),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(_opacity(tester).opacity, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('popover-out leaves upward toward 4px at 0.98 and is gone '
        'after --dur-out-near (108ms)', (tester) async {
      await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
      await _open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      final dy = _translate(tester).dy;
      expect(dy, lessThan(0));
      expect(dy, greaterThan(-4));
      expect(_scale(tester), lessThan(1));
      expect(_scale(tester), greaterThan(0.98));
      expect(_opacity(tester).opacity, lessThan(1));
      await tester.pump(const Duration(milliseconds: 46));
      expect(find.byType(CloudyModal), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.byType(CloudyModal), findsNothing);
    });

    for (final (name, platform, reduce) in const [
      ('linux', TargetPlatform.linux, false),
      ('android', TargetPlatform.android, false),
      ('reduced motion', TargetPlatform.linux, true),
    ]) {
      testWidgets('$name: popped 100ms into popover-in it leaves from the pose '
          'on screen, with no jump', (tester) async {
        final result = _Result();
        await tester.pumpWidget(
          _app(
            result: result,
            modal: _dialog,
            platform: platform,
            reduceMotion: reduce,
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        Map<String, double> pose() => {
          'opacity': _opacity(tester).opacity,
          'dy': _translate(tester).dy,
          'scale': _scale(tester),
          'scrim': _scrimColor(tester).a,
        };
        final shown = pose();
        expect(shown['opacity'], inExclusiveRange(0, 1));
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        expectSamePose(pose(), shown, when: 'on the pop frame');
        // popover-out over the full --dur-out-near: 4px up at 0.98, or the
        // fade alone under reduced motion.
        await expectPoseRun(
          tester,
          pose,
          from: shown,
          to: reduce
              ? const {'opacity': 0, 'dy': 0, 'scale': 1, 'scrim': 0}
              : const {'opacity': 0, 'dy': -4, 'scale': 0.98, 'scrim': 0},
          share: exitShare,
          phase: 'exit',
          steps: const [16, 32, 50],
        );
        expect(find.byType(CloudyModal), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.byType(CloudyModal), findsNothing);
        expect(result.done, isTrue);
      });
    }

    // Reduced motion changes the share of the push the panel's fade plays
    // over, which rebinds the route's clock mid-exit: only on Android, whose
    // spring lengthens the push past --dur-near, so only on the arm whose push
    // ran unreduced. The other arm pins the exit's clock across the flip.
    for (final reduce in [false, true]) {
      testWidgets('reduced motion turned ${reduce ? 'off' : 'on'} 40ms into a '
          'pop keeps the fades where they are', (tester) async {
        final result = _Result();
        Widget app({required bool reduceMotion}) => _app(
          result: result,
          modal: _dialog,
          platform: TargetPlatform.android,
          reduceMotion: reduceMotion,
        );
        // The fades only: the flip itself drops or restores the transforms.
        Map<String, double> fades() => {
          'opacity': _opacity(tester).opacity,
          'scrim': _scrimColor(tester).a,
        };
        await tester.pumpWidget(app(reduceMotion: reduce));
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        final atPop = fades();
        await tester.pump(const Duration(milliseconds: 40));
        final shown = fades();
        expect(shown['opacity'], inExclusiveRange(0, 1));
        await tester.pumpWidget(app(reduceMotion: !reduce));
        expectSamePose(fades(), shown, when: 'on the flip frame');
        // The exit keeps its clock: the pose the pop left from, run on to
        // the end over the full --dur-out-near, timed from the pop.
        await expectPoseRun(
          tester,
          fades,
          from: atPop,
          to: const {'opacity': 0, 'scrim': 0},
          share: exitShare,
          phase: 'exit',
          steps: const [16, 32, 10],
          since: const Duration(milliseconds: 40),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CloudyModal), findsNothing);
        expect(result.done, isTrue);
      });
    }

    // The span back to 1 mid-exit: an unreduced push flipped on before the pop
    // and off during it.
    testWidgets('android: reduced motion turned off 40ms into a pop, after a '
        'flip on, keeps the fades where they are', (tester) async {
      final result = _Result();
      Widget app({required bool reduceMotion}) => _app(
        result: result,
        modal: _dialog,
        platform: TargetPlatform.android,
        reduceMotion: reduceMotion,
      );
      Map<String, double> fades() => {
        'opacity': _opacity(tester).opacity,
        'scrim': _scrimColor(tester).a,
      };
      await tester.pumpWidget(app(reduceMotion: false));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpWidget(app(reduceMotion: true));
      await tester.pump(const Duration(milliseconds: 40));
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      final atPop = fades();
      await tester.pump(const Duration(milliseconds: 40));
      final shown = fades();
      expect(shown['opacity'], inExclusiveRange(0, 1));
      await tester.pumpWidget(app(reduceMotion: false));
      expectSamePose(fades(), shown, when: 'on the flip frame');
      await expectPoseRun(
        tester,
        fades,
        from: atPop,
        to: const {'opacity': 0, 'scrim': 0},
        share: exitShare,
        phase: 'exit',
        steps: const [16, 32, 10],
        since: const Duration(milliseconds: 40),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.done, isTrue);
    });

    // A route with a delegated transition pushed on top wraps the leaving
    // modal's transitions in that transition, moving them to a new parent.
    testWidgets('a route with a delegated transition pushed 40ms into a pop '
        'leaves the exit where it is', (tester) async {
      Map<String, double> pose() => {
        'opacity': _opacity(tester).opacity,
        'dy': _translate(tester).dy,
        'scale': _scale(tester),
        'scrim': _scrimColor(tester).a,
      };
      await tester.pumpWidget(
        _app(result: _Result(), modal: _dialog, platform: TargetPlatform.macOS),
      );
      await _open(tester);
      final rest = pose();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator))
        ..pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final shown = pose();
      navigator.push(_DelegatingRoute());
      await tester.pump();
      expectSamePose(pose(), shown, when: 'on the push frame');
      await expectPoseRun(
        tester,
        pose,
        from: rest,
        to: const {'opacity': 0, 'dy': -4, 'scale': 0.98, 'scrim': 0},
        share: exitShare,
        phase: 'exit',
        steps: const [16, 32, 10],
        since: const Duration(milliseconds: 40),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
    });

    // An opaque route pushed over a leaving modal unmounts its barrier, whose
    // overlay entry keeps no state; the barrier remounts on the uncover frame
    // and carries on with the exit the pop started.
    for (final (name, entrance) in const [
      ('at rest', null),
      ('100ms into popover-in', Duration(milliseconds: 100)),
    ]) {
      testWidgets('popped $name, an opaque route pushed and removed 20ms into '
          'the pop leaves the scrim and panel on the exit', (tester) async {
        Map<String, double> pose() => {
          'opacity': _opacity(tester).opacity,
          'dy': _translate(tester).dy,
          'scale': _scale(tester),
          'scrim': _scrimColor(tester).a,
        };
        await tester.pumpWidget(
          _app(
            result: _Result(),
            modal: _dialog,
            platform: TargetPlatform.macOS,
          ),
        );
        if (entrance == null) {
          await _open(tester);
        } else {
          await tester.tap(find.text('Open'));
          await tester.pump();
          await tester.pump(entrance);
        }
        final shown = pose();
        final navigator = tester.state<NavigatorState>(find.byType(Navigator))
          ..pop();
        await tester.pump();
        expectSamePose(pose(), shown, when: 'on the pop frame');
        await tester.pump(const Duration(milliseconds: 20));
        final cover = PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
        );
        navigator.push(cover);
        await tester.pump();
        expect(
          find.byKey(_scrim, skipOffstage: false),
          findsNothing,
          reason: 'the barrier unmounts under an opaque route',
        );
        navigator.removeRoute(cover);
        await tester.pump();
        const to = <String, double>{
          'opacity': 0,
          'dy': -4,
          'scale': 0.98,
          'scrim': 0,
        };
        expectSamePose(
          pose(),
          lerpPose(
            shown,
            to,
            (key) => exitShare(key, const Duration(milliseconds: 20)),
          ),
          when: 'on the uncover frame',
        );
        await expectPoseRun(
          tester,
          pose,
          from: shown,
          to: to,
          share: exitShare,
          phase: 'exit',
          steps: const [16, 32, 30],
          since: const Duration(milliseconds: 20),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CloudyModal), findsNothing);
      });
    }

    // The barrier remounted mid-entrance carries on with the entrance, never
    // with an exit the route has not started.
    testWidgets('an opaque route pushed and removed 40ms into popover-in '
        'leaves the scrim on the entrance', (tester) async {
      await tester.pumpWidget(
        _app(result: _Result(), modal: _dialog, platform: TargetPlatform.macOS),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final cover = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
      );
      navigator.push(cover);
      await tester.pump();
      expect(
        find.byKey(_scrim, skipOffstage: false),
        findsNothing,
        reason: 'the barrier unmounts under an opaque route',
      );
      navigator.removeRoute(cover);
      var elapsed = const Duration(milliseconds: 40);
      for (final step in const [0, 30, 60]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final ms = elapsed.inMilliseconds;
        expect(
          _scrimColor(tester).a,
          closeTo(
            cloudyMocha.backdrop.a *
                webStandard.transform(math.min(1, ms / 180)),
            1e-6,
          ),
          reason: 'scrim at ${ms}ms',
        );
      }
    });

    for (final platform in const [
      TargetPlatform.linux,
      TargetPlatform.android,
    ]) {
      testWidgets('${platform.name}: an ordinary pop fades the scrim out '
          'across the whole exit, from its first frame', (tester) async {
        await tester.pumpWidget(
          _app(result: _Result(), modal: _dialog, platform: platform),
        );
        await _open(tester);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        var last = _scrimColor(tester).a;
        var frames = 0;
        while (find.byType(CloudyModal).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 16));
          if (find.byType(CloudyModal).evaluate().isEmpty) break;
          final now = _scrimColor(tester).a;
          expect(now, lessThan(last), reason: 'scrim at frame $frames');
          last = now;
          frames++;
        }
        expect(frames, greaterThan(3));
      });
    }

    testWidgets('an app that forces motion on under the OS flag gets the '
        'whole exit move', (tester) async {
      osRemoveAnimations(tester);
      await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
      await _open(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      // Mid-exit the panel moves and shrinks: the move, not the reduced fade.
      expect(_translate(tester).dy, lessThan(0));
      expect(_scale(tester), lessThan(1));
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
    });

    for (final os in [false, true]) {
      testWidgets(
        'reduced motion: an ordinary pop fades the panel out from its '
        'first exit frame${os ? ' (the OS flag)' : ''}',
        (tester) async {
          if (os) osRemoveAnimations(tester);
          await tester.pumpWidget(
            _app(result: _Result(), modal: _dialog, reduceMotion: true),
          );
          await _open(tester);
          tester.state<NavigatorState>(find.byType(Navigator)).pop();
          await tester.pump();
          var last = _opacity(tester).opacity;
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            final now = _opacity(tester).opacity;
            expect(now, lessThan(last), reason: 'opacity at frame $i');
            last = now;
          }
        },
      );
    }

    testWidgets('android: popover-in moves on the fast spring, the panel and '
        'the scrim fade over --dur-near', (tester) async {
      await tester.pumpWidget(
        _app(
          result: _Result(),
          modal: _dialog,
          platform: TargetPlatform.android,
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      var elapsed = Duration.zero;
      for (final step in const [45, 45, 90, 90]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final x = springAt(m3Fast, elapsed);
        final ms = elapsed.inMilliseconds;
        expect(
          _opacity(tester).opacity,
          closeTo(webEaseOut.transform(math.min(1, ms / 180)), 1e-6),
          reason: 'opacity at ${ms}ms',
        );
        expect(_translate(tester).dy, closeTo(-4 * (1 - x), 1e-6));
        expect(_scale(tester), closeTo(0.98 + 0.02 * x, 1e-6));
        expect(
          _scrimColor(tester).a,
          closeTo(
            cloudyMocha.backdrop.a *
                webStandard.transform(math.min(1, ms / 180)),
            1e-6,
          ),
          reason: 'scrim at ${ms}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_translate(tester), Offset.zero);
      expect(_scale(tester), 1);
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion keeps the fade over --dur-near and drops the '
          'move${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(
          _app(result: _Result(), modal: _dialog, reduceMotion: true),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        expect(_translate(tester), Offset.zero);
        expect(_scale(tester), 1);
        expect(_opacity(tester).opacity, greaterThan(0));
        expect(_opacity(tester).opacity, lessThan(1));
        // `fade-in` over --dur-near: whole at 180ms.
        await tester.pump(const Duration(milliseconds: 90));
        expect(_opacity(tester).opacity, 1);
      });
    }

    testWidgets('the scrim fades in on its colour over --dur-near, under no '
        'opacity, across the window', (tester) async {
      _window(tester, const Size(800, 600));
      await tester.pumpWidget(_app(result: _Result(), modal: _dialog));
      await tester.tap(find.text('Open'));
      await tester.pump();
      const p = cloudyMocha;
      expect(_scrimColor(tester).a, 0);
      await tester.pump(const Duration(milliseconds: 90));
      expect(_scrimColor(tester).a, greaterThan(0));
      expect(_scrimColor(tester).a, lessThan(p.backdrop.a));
      await tester.pump(const Duration(milliseconds: 90));
      expect(_scrimColor(tester), p.backdrop);
      // The panel's fade runs on the same token: both are whole together.
      expect(_opacity(tester).opacity, 1);
      expect(
        tester.getRect(find.byKey(_scrim)),
        Offset.zero & const Size(800, 600),
      );
      expect(
        find.ancestor(of: find.byKey(_scrim), matching: find.byType(Opacity)),
        findsNothing,
      );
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
        'tonal ${brightness.name}: surface-1 on --r-2 with --elev-float and '
        'its --lit-2 edge, content clipped to --r-2',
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
          expect(decoration.boxShadow, p.elevFloat);
          expect(decoration.border, p.litEdge2);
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

  testWidgets('on a phone the panel centres in, and caps at 92% of, the safe '
      'area, the 16px gutter inside it', (tester) async {
    _window(tester, const Size(402, 874));
    tester.view
      ..padding = const FakeViewPadding(top: 62, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
    await tester.pumpWidget(
      _app(
        result: _Result(),
        modal: (context) => const CloudyModal(
          head: Text('Terms'),
          body: SizedBox(height: 2000),
        ),
      ),
    );
    await _open(tester);
    final panel = tester.getRect(find.byKey(_panel));
    // By hand: the safe area is 874 - 62 - 34 = 778 tall; 92% of it is
    // 715.76, centred: (778 - 715.76) / 2 = 31.12 below the safe top,
    // 62 + 31.12 = 93.12 down, its bottom at 808.88.
    expect(panel.top, closeTo(93.12, 1e-6));
    expect(panel.bottom, closeTo(808.88, 1e-6));
    expect(panel.top, greaterThanOrEqualTo(62 + 16));
    expect(panel.bottom, lessThanOrEqualTo(874 - 34 - 16));
    expect(panel.left, 16);
    expect(panel.width, 370);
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
