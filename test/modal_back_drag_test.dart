// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// On Android 14+ a predictive back drag over a dismissible showCloudyModal or
// an alert with a cancel action scrubs the exit the back button plays
// (`popover-out` and the scrim's fade, on one share), from the pose on
// screen: a commit finishes that exit from where the drag left it and closes
// the surface as a back does (the alert with its cancel action's value), a
// cancel springs back from the pose as an entrance. A surface a back would
// not close takes no drag. Reduced motion keeps the fade and drops the move.
// The oracles are the web's curves and the M3 spring, typed in the helpers.
import 'dart:io';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';
import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const ValueKey<String> _opacityKey = ValueKey('cloudyPanelOpacity');
const ValueKey<String> _translateKey = ValueKey('cloudyPanelTranslate');
const ValueKey<String> _scaleKey = ValueKey('cloudyPanelScale');
const ValueKey<String> _scrimKey = ValueKey('cloudyScrim');

/// `popover-out`'s end: 4px up at 0.98, transparent, the scrim gone.
const Map<String, double> _end = {
  'opacity': 0,
  'dy': -4,
  'scale': 0.98,
  'scrim': 0,
};

/// The reduced exit's end: the fades alone.
const Map<String, double> _reducedEnd = {
  'opacity': 0,
  'dy': 0,
  'scale': 1,
  'scrim': 0,
};

/// The pose at rest on the test theme: the scrim at the backdrop's own alpha,
/// the share a drag or a pop starts from once the entrance has run out.
final Map<String, double> _rest = {
  'opacity': 1,
  'dy': 0,
  'scale': 1,
  'scrim': cloudyMocha.backdrop.a,
};

/// What the opened surface resolved to, once it did.
class _Result {
  bool done = false;
  Object? value;
  int count = 0;

  void land(Object? value) {
    done = true;
    count++;
    this.value = value;
  }
}

Future<void> _drag(WidgetTester tester, double progress) async {
  await backGesture(tester, 'startBackGesture');
  await backGesture(tester, 'updateBackGestureProgress', progress: progress);
}

/// An app whose button `Open` runs [open] from the home page's context.
Widget _app({
  required Future<void> Function(BuildContext context) open,
  TargetPlatform platform = TargetPlatform.android,
  bool reduceMotion = false,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: child!,
  ),
  home: Builder(
    builder: (context) => Align(
      alignment: Alignment.topLeft,
      child: CloudyButton(label: 'Open', onPressed: () => open(context)),
    ),
  ),
);

/// A modal with a head, a body and one action holding [focus].
Widget _dialog(BuildContext context, {FocusNode? focus, Key? bodyKey}) =>
    CloudyModal(
      head: const Text('Discard changes?'),
      body: Text('Your edits will be lost.', key: bodyKey),
      actions: [
        CloudyButton(
          label: 'Discard',
          focusNode: focus,
          onPressed: () => Navigator.pop(context, 'yes'),
        ),
      ],
    );

Future<void> Function(BuildContext) _modal(
  _Result result, {
  bool barrierDismissible = true,
  FocusNode? focus,
}) =>
    (context) async => result.land(
      await showCloudyModal<Object>(
        context: context,
        barrierDismissible: barrierDismissible,
        builder: (c) => _dialog(c, focus: focus),
      ),
    );

Future<void> Function(BuildContext) _alert(
  _Result result, {
  bool cancel = true,
}) =>
    (context) async => result.land(
      await showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        actions: [
          if (cancel)
            const CloudyAlertAction(
              label: 'Cancel',
              value: 'cancel',
              role: CloudyAlertRole.cancel,
            ),
          const CloudyAlertAction(
            label: 'Delete',
            value: 'delete',
            role: CloudyAlertRole.destructive,
          ),
        ],
      ),
    );

Future<void> _open(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

/// Pushes an opaque zero-duration route over the modal and removes it again,
/// so the barrier unmounts and comes back fresh, as a leaving modal's scrim
/// faces under a cover.
Future<void> _coverRoundTrip(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  final cover = PageRouteBuilder<void>(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
  );
  navigator.push(cover);
  await tester.pump();
  expect(
    find.byKey(_scrimKey, skipOffstage: false),
    findsNothing,
    reason: 'the barrier unmounts under an opaque route',
  );
  navigator.removeRoute(cover);
  await tester.pump();
}

/// Pushes the same opaque cover over the surface and runs [under] while it
/// holds the barrier unmounted, then removes it without pumping: the caller's
/// next pump is the uncover frame.
Future<void> _coverThrough(
  WidgetTester tester,
  Future<void> Function() under,
) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  final cover = PageRouteBuilder<void>(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
  );
  navigator.push(cover);
  await tester.pump();
  expect(
    find.byKey(_scrimKey, skipOffstage: false),
    findsNothing,
    reason: 'the barrier unmounts under an opaque route',
  );
  await under();
  navigator.removeRoute(cover);
}

/// Puts a local history entry on the modal's route once mounted, as an inline
/// search inside the content would.
class _LocalEntry extends StatefulWidget {
  /// Constructs the widget.
  // ignore: unnecessary_type_name_in_constructor
  const _LocalEntry({required this.log, required this.child});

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

/// The panel's pose and the scrim's alpha, read off [within] (the one panel
/// on screen by default).
Map<String, double> _pose(WidgetTester tester, {Finder? within}) {
  Finder of(Key key) => within == null
      ? find.byKey(key)
      : find.ancestor(of: within, matching: find.byKey(key));
  final translate = tester.widget<Transform>(of(_translateKey)).transform;
  return {
    'opacity': tester.widget<Opacity>(of(_opacityKey)).opacity,
    'dy': translate.storage[13],
    'scale': tester.widget<Transform>(of(_scaleKey)).transform.storage[0],
    if (within == null)
      'scrim': tester.widget<ColoredBox>(find.byKey(_scrimKey)).color.a,
  };
}

/// [rest]'s exit [share] of its run toward [end], on the web's standard curve.
Map<String, double> _exitAt(
  Map<String, double> rest,
  double share, {
  Map<String, double> end = _end,
}) => lerpPose(rest, end, (_) => webStandard.transform(share));

/// The exit run on from a drag left at [progress], the time elapsed since
/// the commit: the share keeps the exit's own rate over --dur-out-near.
double Function(String, Duration) _exitFrom(double progress) =>
    (_, elapsed) => webStandard.transform(
      math.min(
        1,
        progress + elapsed.inMicroseconds / CloudyMotion.outNear.inMicroseconds,
      ),
    );

/// A reduced entrance: every reading on the web's standard curve over
/// --dur-near.
double _reducedEntrance(String key, Duration elapsed) => webStandard.transform(
  math.min(1, elapsed.inMicroseconds / CloudyMotion.near.inMicroseconds),
);

/// The pose [elapsed] into a spring back from [cancelled] to [rest], on the
/// Android entrance the cancel runs, or on the reduced fade's one curve.
Map<String, double> _springBackAt(
  Map<String, double> cancelled,
  Map<String, double> rest,
  Duration elapsed, {
  required bool reduced,
}) => lerpPose(
  cancelled,
  rest,
  (key) => reduced
      ? _reducedEntrance(key, elapsed)
      : entranceShare(TargetPlatform.android)(key, elapsed),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('a dismissible modal', () {
    testWidgets('the drag scrubs popover-out and the scrim on one share, '
        'from the pose at rest', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      final rest = _pose(tester);
      expect(rest['opacity'], 1);
      expect(rest['scrim'], greaterThan(0));
      await backGesture(tester, 'startBackGesture');
      expectSamePose(_pose(tester), rest, when: 'at the drag start');
      for (final progress in [0.3, 0.7, 0.2]) {
        await backGesture(
          tester,
          'updateBackGestureProgress',
          progress: progress,
        );
        expectSamePose(
          _pose(tester),
          _exitAt(rest, progress),
          when: 'at progress $progress',
        );
      }
      expect(find.byType(CloudyModal), findsOneWidget);
    });

    testWidgets('a button-shaped back event takes no drag; the plain back '
        'closes it', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      await backGesture(tester, 'startBackGesture', button: true);
      await backGesture(
        tester,
        'updateBackGestureProgress',
        progress: 0.6,
        button: true,
      );
      expectSamePose(_pose(tester), rest, when: 'mid-drag');
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.value, isNull);
    });

    testWidgets('a commit finishes the exit from the drag at its own rate and '
        'resolves null', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      await _drag(tester, 0.4);
      await backGesture(tester, 'commitBackGesture');
      expectSamePose(
        _pose(tester),
        _exitAt(rest, 0.4),
        when: 'on the commit frame',
      );
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: rest,
        to: _end,
        share: _exitFrom(0.4),
        phase: 'exit',
        steps: const [16, 16, 16],
      );
      expect(find.byType(CloudyModal), findsOneWidget);
      // 0.6 of --dur-out-near (64.8ms) after the commit the exit is over.
      await tester.pump(const Duration(milliseconds: 17));
      expect(find.byType(CloudyModal), findsNothing);
      await tester.pumpAndSettle();
      expect(result.done, isTrue);
      expect(result.value, isNull);
    });

    testWidgets('a commit at the end of the drag closes it', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      await _drag(tester, 1);
      expect(_pose(tester)['opacity'], 0);
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.done, isTrue);
    });

    for (final forced in [false, true]) {
      testWidgets('a cancel springs back from the pose as the entrance'
          '${forced ? ', forced over the OS remove-animations flag' : ''}', (
        tester,
      ) async {
        if (forced) osRemoveAnimations(tester);
        final result = _Result();
        await _open(tester, _app(open: _modal(result)));
        final rest = _pose(tester);
        await _drag(tester, 0.5);
        final shown = _pose(tester);
        expectSamePose(shown, _exitAt(rest, 0.5), when: 'half way');
        await backGesture(tester, 'cancelBackGesture');
        expectSamePose(_pose(tester), shown, when: 'on the cancel frame');
        await expectPoseRun(
          tester,
          () => _pose(tester),
          from: shown,
          to: rest,
          share: entranceShare(TargetPlatform.android),
          phase: 'spring back',
        );
        await tester.pumpAndSettle();
        expect(_pose(tester)['opacity'], 1);
        expect(_pose(tester)['dy'], 0);
        expect(find.byType(CloudyModal), findsOneWidget);
        expect(result.done, isFalse);
      });
    }

    testWidgets('a drag mid-entrance takes the pose on screen', (tester) async {
      await tester.pumpWidget(_app(open: _modal(_Result())));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final shown = _pose(tester);
      expect(shown['opacity'], inExclusiveRange(0, 1));
      await backGesture(tester, 'startBackGesture');
      expectSamePose(_pose(tester), shown, when: 'at the drag start');
      await tester.pump(const Duration(milliseconds: 16));
      expectSamePose(_pose(tester), shown, when: 'held by the drag');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expectSamePose(
        _pose(tester),
        lerpPose(shown, _end, (_) => webStandard.transform(0.5)),
        when: 'half way',
      );
    });

    testWidgets('an opaque route pushed and removed while a drag holds '
        'leaves the scrim on the drag pose', (tester) async {
      await tester.pumpWidget(_app(open: _modal(_Result())));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await _drag(tester, 0.5);
      final shown = _pose(tester);
      expect(shown['opacity'], lessThan(1), reason: 'the drag runs');
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final cover = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
      );
      navigator.push(cover);
      await tester.pump();
      expect(
        find.byKey(_scrimKey, skipOffstage: false),
        findsNothing,
        reason: 'the barrier unmounts under an opaque route',
      );
      navigator.removeRoute(cover);
      await tester.pump();
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
    });

    testWidgets('a drag mid-exit takes nothing: the exit runs on', (
      tester,
    ) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      await _drag(tester, 0.9);
      expectSamePose(
        _pose(tester),
        lerpPose(
          rest,
          _end,
          (key) => exitShare(key, const Duration(milliseconds: 30)),
        ),
        when: '30ms into the exit',
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    testWidgets('a reopened modal takes the drag over the leaving one', (
      tester,
    ) async {
      final second = _Result();
      var opens = 0;
      await _open(
        tester,
        _app(
          open: (context) =>
              (opens++ == 0 ? _modal(_Result()) : _modal(second))(context),
        ),
      );
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(find.text('Open'), warnIfMissed: false);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsOneWidget);
      final rest = _pose(tester);
      await _drag(tester, 0.5);
      expectSamePose(_pose(tester), _exitAt(rest, 0.5), when: 'half way');
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(second.done, isTrue);
    });

    testWidgets('a back button right after a cancel leaves from the pose on '
        'screen over the full exit', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      await _drag(tester, 0.5);
      expectSamePose(_pose(tester), _exitAt(rest, 0.5), when: 'half way');
      await backGesture(tester, 'cancelBackGesture');
      await tester.pump(const Duration(milliseconds: 16));
      final shown = _pose(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expectSamePose(_pose(tester), shown, when: 'on the pop frame');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: shown,
        to: _end,
        share: exitShare,
        phase: 'exit',
        steps: const [16, 32, 50],
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    testWidgets('a drag started and cancelled without moving leaves the pose '
        'at rest', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      final rest = _pose(tester);
      await backGesture(tester, 'startBackGesture');
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), rest, when: 'after the cancel');
      expect(find.byType(CloudyModal), findsOneWidget);
    });

    testWidgets('an opaque route pushed and removed mid-spring-back leaves '
        'the scrim on the share it had', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      await _drag(tester, 0.5);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pump(const Duration(milliseconds: 40));
      final shown = _pose(tester);
      expect(shown['opacity'], lessThan(1), reason: 'the spring back runs');
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final cover = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
      );
      navigator.push(cover);
      await tester.pump();
      expect(
        find.byKey(_scrimKey, skipOffstage: false),
        findsNothing,
        reason: 'the barrier unmounts under an opaque route',
      );
      navigator.removeRoute(cover);
      await tester.pump();
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
    });

    testWidgets('an opaque route pushed and removed on an exit from a spring '
        'back leaves the scrim on the share it had', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      await _drag(tester, 0.5);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pump(const Duration(milliseconds: 40));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator))
        ..pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final shown = _pose(tester);
      expect(shown['scrim'], greaterThan(0));
      final cover = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
      );
      navigator.push(cover);
      await tester.pump();
      expect(
        find.byKey(_scrimKey, skipOffstage: false),
        findsNothing,
        reason: 'the barrier unmounts under an opaque route',
      );
      navigator.removeRoute(cover);
      await tester.pump();
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
    });

    testWidgets('a cover 8ms into the exit from a pop at rest leaves the '
        'scrim on the share it had', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 8));
      final shown = _pose(tester);
      expect(shown['scrim'], greaterThan(0), reason: 'the exit runs');
      await _coverRoundTrip(tester);
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    for (final (progress, elapsed) in const [(0.3, 8), (0.5, 8), (0.5, 16)]) {
      testWidgets('a cover ${elapsed}ms into the exit from a drag committed '
          'at $progress leaves the scrim on the share it had', (tester) async {
        final result = _Result();
        await _open(tester, _app(open: _modal(result)));
        await _drag(tester, progress);
        await backGesture(tester, 'commitBackGesture');
        await tester.pump(Duration(milliseconds: elapsed));
        final shown = _pose(tester);
        expect(shown['scrim'], greaterThan(0), reason: 'the exit runs');
        await _coverRoundTrip(tester);
        expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
        await tester.pumpAndSettle();
        expect(find.byType(CloudyModal), findsNothing);
        expect(result.count, 1);
      });
    }

    testWidgets('a cover 8ms into the exit an app pop began mid-drag leaves '
        'the scrim on the share it had', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      await _drag(tester, 0.4);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 8));
      final shown = _pose(tester);
      expect(shown['scrim'], greaterThan(0), reason: 'the exit runs');
      await _coverRoundTrip(tester);
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    testWidgets('a cover 8ms into the exit from a drag committed '
        'mid-entrance leaves the scrim on the share it had', (tester) async {
      final result = _Result();
      await tester.pumpWidget(_app(open: _modal(result)));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await _drag(tester, 0.5);
      await backGesture(tester, 'commitBackGesture');
      await tester.pump(const Duration(milliseconds: 8));
      final shown = _pose(tester);
      expect(shown['scrim'], greaterThan(0), reason: 'the exit runs');
      await _coverRoundTrip(tester);
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    testWidgets('a cover mid-way through a second drag from a spring back '
        'leaves the scrim on the share it had', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      await _drag(tester, 0.5);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pump(const Duration(milliseconds: 40));
      await _drag(tester, 0.5);
      final shown = _pose(tester);
      expect(
        shown['scrim'],
        lessThan(1),
        reason: 'the second drag holds the scrim part way',
      );
      expect(shown['scrim'], greaterThan(0));
      await _coverRoundTrip(tester);
      expectSamePose(_pose(tester), shown, when: 'on the uncover frame');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsOneWidget);
    });

    testWidgets('a spring back that settled leaves the next drag and a '
        'remounted barrier at the rest share', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      final rest = _pose(tester);
      await _drag(tester, 0.5);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), rest, when: 'after the spring back');
      // The cancelled drag's start share outlives its spring back: a barrier
      // remounted at rest still opens at the share the pose shows.
      await _coverRoundTrip(tester);
      expectSamePose(_pose(tester), rest, when: 'on the uncover frame');
      await _drag(tester, 0.5);
      final shown = _pose(tester);
      expectSamePose(shown, _exitAt(rest, 0.5), when: 'half way');
      await _coverRoundTrip(tester);
      expectSamePose(_pose(tester), shown, when: 'on the second uncover');
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), rest, when: 'after the second cancel');
    });

    testWidgets('a pop under a cover once the entrance ran out starts the '
        'exit from the pose on screen', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(result.count, 1);
      // A second modal, entered afresh, so the entrance is still running when
      // the cover goes up.
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final cover = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
      );
      navigator.push(cover);
      await tester.pump();
      expect(
        find.byKey(_scrimKey, skipOffstage: false),
        findsNothing,
        reason: 'the barrier unmounts under an opaque route',
      );
      // The entrance runs on under the cover: the pop leaves a rest pose.
      await tester.pump(const Duration(milliseconds: 600));
      navigator.popUntil((route) => route.isFirst);
      await tester.pump();
      expectSamePose(_pose(tester), rest, when: 'on the uncover frame');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: rest,
        to: _end,
        share: exitShare,
        phase: 'exit',
        steps: const [16, 16, 16],
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 2);
    });

    testWidgets('a cancel under a cover after the drag moved on starts the '
        'spring back from the pose on screen', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      final rest = _pose(tester);
      await _drag(tester, 0.5);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final cover = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
      );
      navigator.push(cover);
      await tester.pump();
      expect(
        find.byKey(_scrimKey, skipOffstage: false),
        findsNothing,
        reason: 'the barrier unmounts under an opaque route',
      );
      // The gesture's held updates move the pose while no barrier paints it.
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.8);
      await backGesture(tester, 'cancelBackGesture');
      navigator.removeRoute(cover);
      await tester.pump();
      expectSamePose(
        _pose(tester),
        _exitAt(rest, 0.8),
        when: 'on the uncover frame',
      );
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), rest, when: 'after the spring back');
      expect(find.byType(CloudyModal), findsOneWidget);
    });

    testWidgets('a modal holding a local history entry takes no drag; the '
        'commit removes the entry and leaves the modal', (tester) async {
      final log = <String>[];
      await _open(
        tester,
        _app(
          open: (context) async {
            await showCloudyModal<Object>(
              context: context,
              builder: (c) => _LocalEntry(log: log, child: _dialog(c)),
            );
          },
        ),
      );
      final rest = _pose(tester);
      await _drag(tester, 0.6);
      expectSamePose(_pose(tester), rest, when: 'mid-drag');
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(log, ['entry removed']);
      expect(find.byType(CloudyModal), findsOneWidget);
      expectSamePose(_pose(tester), rest, when: 'after the commit');
    });

    testWidgets('a second drag mid-way through the spring back takes the pose '
        'on screen', (tester) async {
      await _open(tester, _app(open: _modal(_Result())));
      await _drag(tester, 0.5);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pump(const Duration(milliseconds: 40));
      final shown = _pose(tester);
      await backGesture(tester, 'startBackGesture');
      expectSamePose(_pose(tester), shown, when: 'at the second start');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expectSamePose(
        _pose(tester),
        lerpPose(shown, _end, (_) => webStandard.transform(0.5)),
        when: 'half way through the second drag',
      );
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
    });

    testWidgets('over a modal only the top one previews and pops', (
      tester,
    ) async {
      final top = _Result();
      final bottom = _Result();
      await _open(
        tester,
        _app(
          open: (context) async => bottom.land(
            await showCloudyModal<Object>(
              context: context,
              builder: (c) => CloudyModal(
                body: const Text('bottom', key: ValueKey('bottomBody')),
                actions: [
                  CloudyButton(
                    label: 'More',
                    onPressed: () async => top.land(
                      await showCloudyModal<Object>(
                        context: c,
                        builder: (c) =>
                            _dialog(c, bodyKey: const ValueKey('topBody')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      final bottomPanel = find.byKey(
        const ValueKey('bottomBody'),
        skipOffstage: false,
      );
      final topPanel = find.byKey(const ValueKey('topBody'));
      final bottomRest = _pose(tester, within: bottomPanel);
      final topRest = _pose(tester, within: topPanel);
      await _drag(tester, 0.5);
      expectSamePose(
        _pose(tester, within: topPanel),
        lerpPose(topRest, _end, (_) => webStandard.transform(0.5)),
        when: 'the top one half way',
      );
      expectSamePose(
        _pose(tester, within: bottomPanel),
        bottomRest,
        when: 'the bottom one',
      );
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(top.done, isTrue);
      expect(bottom.done, isFalse);
      expect(find.byType(CloudyModal), findsOneWidget);
    });

    testWidgets('focus stays in the modal through the drag and its cancel', (
      tester,
    ) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await _open(tester, _app(open: _modal(_Result(), focus: focus)));
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      await _drag(tester, 0.6);
      expect(_pose(tester)['opacity'], lessThan(1), reason: 'the drag runs');
      expect(focus.hasPrimaryFocus, isTrue);
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      await _drag(tester, 0.6);
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
    });

    testWidgets('the dialog stays named and scoped mid-drag and after a '
        'cancel', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, _app(open: _modal(_Result())));
      final panel = find.byKey(const ValueKey('cloudyModalPanel'));
      await _drag(tester, 0.6);
      expect(
        tester.getSemantics(panel),
        isSemantics(label: 'Dialog', scopesRoute: true, namesRoute: true),
      );
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(panel),
        isSemantics(label: 'Dialog', scopesRoute: true, namesRoute: true),
      );
      semantics.dispose();
    });

    testWidgets('a route pushed over the modal mid-drag: the commit pops it '
        'and the modal springs back', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      await _drag(tester, 0.5);
      expect(_pose(tester)['opacity'], lessThan(1), reason: 'the drag runs');
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => const SizedBox(key: ValueKey('cover')),
            ),
          );
      await tester.pumpAndSettle();
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cover')), findsNothing);
      expect(find.byType(CloudyModal), findsOneWidget);
      expect(_pose(tester)['opacity'], 1);
      expect(result.done, isFalse);
    });

    testWidgets('an app pop mid-drag runs the exit on from the drag; the '
        "drag's later events leave it and the page", (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      await _drag(tester, 0.4);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      expectSamePose(_pose(tester), _exitAt(rest, 0.4), when: 'on the pop');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: rest,
        to: _end,
        share: _exitFrom(0.4),
        phase: 'exit',
        steps: const [16],
      );
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.1);
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: rest,
        to: _end,
        share: _exitFrom(0.4),
        phase: 'exit after an update',
        steps: const [16],
        since: const Duration(milliseconds: 16),
      );
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(find.text('Open'), findsOneWidget);
      expect(result.count, 1);
      expect(result.value, isNull);
    });

    testWidgets('an app pop mid-drag, then the gesture cancels: the exit '
        'runs on and closes it', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      await _drag(tester, 0.4);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    testWidgets('an app pop mid-drag, then the commit, pops nothing else', (
      tester,
    ) async {
      final result = _Result();
      await tester.pumpWidget(_app(open: _modal(result)));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator))
        ..push(
          PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => Align(
              alignment: Alignment.topLeft,
              child: CloudyButton(
                label: 'Earlier',
                onPressed: () => _modal(result)(context),
              ),
            ),
          ),
        );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Earlier'));
      await tester.pumpAndSettle();
      await _drag(tester, 0.4);
      navigator.pop();
      await tester.pump();
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Earlier'), findsOneWidget);
      expect(result.count, 1);
    });

    testWidgets('a modal removed mid-drag ends the gesture quietly', (
      tester,
    ) async {
      await _open(tester, _app(open: _modal(_Result())));
      await _drag(tester, 0.4);
      final route = ModalRoute.of(tester.element(find.byType(CloudyModal)))!;
      tester.state<NavigatorState>(find.byType(Navigator)).removeRoute(route);
      await tester.pumpAndSettle();
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.6);
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Open'), findsOneWidget);
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.linux]) {
      testWidgets('${platform.name}: no drag preview; the commit is the plain '
          'back', (tester) async {
        final result = _Result();
        await _open(tester, _app(open: _modal(result), platform: platform));
        final rest = _pose(tester);
        await _drag(tester, 0.5);
        expectSamePose(_pose(tester), rest, when: 'mid-drag');
        await backGesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(result.done, isTrue);
      });
    }
  });

  group('nested navigators', () {
    /// A home page holding a nested navigator whose page opens the modal on
    /// it ([root] false) or on the root navigator; [handled] wraps the nested
    /// navigator in a `NavigatorPopHandler`.
    Widget nestedApp(
      _Result result, {
      required bool root,
      required bool handled,
    }) {
      final inner = GlobalKey<NavigatorState>();
      final Widget navigator = Navigator(
        key: inner,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (context) => Align(
            alignment: Alignment.topLeft,
            child: CloudyButton(
              label: 'Open',
              onPressed: () async => result.land(
                await showCloudyModal<Object>(
                  context: context,
                  useRootNavigator: root,
                  builder: _dialog,
                ),
              ),
            ),
          ),
        ),
      );
      return MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: handled
            ? NavigatorPopHandler(
                onPopWithResult: (_) => inner.currentState!.maybePop(),
                child: navigator,
              )
            : navigator,
      );
    }

    for (final (root, handled, previews) in const [
      (true, false, true),
      (false, false, false),
      (false, true, true),
    ]) {
      final where = root ? 'on the root navigator' : 'on the nested one';
      final behind = handled ? ' behind a NavigatorPopHandler' : '';
      final outcome = previews
          ? 'the drag scrubs it and the commit closes it'
          : 'the back never reaches it: no preview, it stays';
      testWidgets('$where$behind: $outcome', (tester) async {
        final result = _Result();
        await _open(tester, nestedApp(result, root: root, handled: handled));
        final rest = _pose(tester);
        await _drag(tester, 0.5);
        expectSamePose(
          _pose(tester),
          previews ? _exitAt(rest, 0.5) : rest,
          when: 'half way',
        );
        await backGesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(result.done, previews);
        expect(
          find.byType(CloudyModal),
          previews ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('a cover over the holder when the drag starts: no preview, it '
        'stays', (tester) async {
      final result = _Result();
      await _open(tester, nestedApp(result, root: false, handled: true));
      final rest = _pose(tester);
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            PageRouteBuilder<void>(
              opaque: false,
              pageBuilder: (_, _, _) =>
                  const SizedBox.expand(key: ValueKey('holderCover')),
            ),
          );
      await tester.pumpAndSettle();
      await _drag(tester, 0.5);
      expectSamePose(_pose(tester), rest, when: 'mid-drag under the cover');
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('holderCover')), findsNothing);
      expect(find.byType(CloudyModal), findsOneWidget);
      expect(result.done, isFalse);
    });

    testWidgets('a route pushed over the holder mid-drag: the commit pops it '
        'and the modal springs back', (tester) async {
      final result = _Result();
      await _open(tester, nestedApp(result, root: false, handled: true));
      await _drag(tester, 0.5);
      expect(_pose(tester)['opacity'], lessThan(1), reason: 'the drag runs');
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => const ColoredBox(
                key: ValueKey('holderCover'),
                color: Color(0xFF000000),
              ),
            ),
          );
      await tester.pumpAndSettle();
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('holderCover')), findsNothing);
      expect(find.byType(CloudyModal), findsOneWidget);
      expect(_pose(tester)['opacity'], 1);
      expect(result.done, isFalse);
    });
  });

  group('a non-dismissible modal and an alert with no cancel action', () {
    for (final (name, open) in [
      (
        'a non-dismissible modal',
        (_Result r) => _modal(r, barrierDismissible: false),
      ),
      (
        'an alert with no cancel action',
        (_Result r) => _alert(r, cancel: false),
      ),
    ]) {
      testWidgets('$name takes no drag and stays', (tester) async {
        final result = _Result();
        await _open(tester, _app(open: open(result)));
        final rest = _pose(tester);
        await _drag(tester, 0.6);
        expectSamePose(_pose(tester), rest, when: 'mid-drag');
        await backGesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(find.byType(CloudyModal), findsOneWidget);
        expect(result.done, isFalse);
      });
    }
  });

  group('an alert with a cancel action', () {
    testWidgets('the drag scrubs its exit and the commit runs the cancel '
        'action once', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _alert(result)));
      final rest = _pose(tester);
      await _drag(tester, 0.5);
      expectSamePose(_pose(tester), _exitAt(rest, 0.5), when: 'half way');
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.value, 'cancel');
      expect(result.count, 1);
    });

    testWidgets('a cancelled drag leaves it open; the back button then runs '
        'the cancel action', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _alert(result)));
      await _drag(tester, 0.5);
      expect(_pose(tester)['opacity'], lessThan(1), reason: 'the drag runs');
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(result.done, isFalse);
      expect(_pose(tester)['opacity'], 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(result.value, 'cancel');
      expect(result.count, 1);
    });
  });

  group('reduced motion', () {
    for (final osFlag in [false, true]) {
      testWidgets('the drag keeps the fades and drops the move, and the '
          'cancel fades back${osFlag ? ', the OS flag on too' : ''}', (
        tester,
      ) async {
        if (osFlag) osRemoveAnimations(tester);
        final result = _Result();
        await _open(tester, _app(open: _modal(result), reduceMotion: true));
        final rest = _pose(tester);
        await _drag(tester, 0.5);
        final shown = _pose(tester);
        expectSamePose(
          shown,
          _exitAt(rest, 0.5, end: _reducedEnd),
          when: 'half way',
        );
        await backGesture(tester, 'cancelBackGesture');
        await expectPoseRun(
          tester,
          () => _pose(tester),
          from: shown,
          to: rest,
          share: _reducedEntrance,
          phase: 'fade back',
          steps: const [16, 50, 54],
        );
        await tester.pumpAndSettle();
        expectSamePose(_pose(tester), rest, when: 'faded back');
        await _drag(tester, 0.3);
        await backGesture(tester, 'commitBackGesture');
        await expectPoseRun(
          tester,
          () => _pose(tester),
          from: rest,
          to: _reducedEnd,
          share: _exitFrom(0.3),
          phase: 'exit',
          steps: const [16, 16, 16],
        );
        await tester.pumpAndSettle();
        expect(result.done, isTrue);
      });
    }
  });

  group('a cover leaving in the frame the drag starts', () {
    final surfaces =
        <(String, Future<void> Function(BuildContext) Function(_Result))>[
          ('a modal', _modal),
          ('an alert', _alert),
        ];

    /// Opens [open] and stops it mid-entrance, then holds the opaque cover
    /// over it until the entrance has run out, leaving the uncover frame to
    /// the caller.
    Future<void> enterUnderCover(
      WidgetTester tester,
      Future<void> Function(BuildContext) open, {
      required bool reduced,
    }) async {
      await tester.pumpWidget(_app(open: open, reduceMotion: reduced));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await _coverThrough(
        tester,
        () => tester.pump(const Duration(milliseconds: 600)),
      );
    }

    /// Starts the drag in the uncover frame, moves it half way and cancels
    /// it, reading every frame against the pose on screen.
    Future<void> expectDragFromRest(
      WidgetTester tester, {
      required bool reduced,
    }) async {
      await backGesture(tester, 'startBackGesture');
      expectSamePose(_pose(tester), _rest, when: 'at the drag start');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expectSamePose(
        _pose(tester),
        _exitAt(_rest, 0.5, end: reduced ? _reducedEnd : _end),
        when: 'half way',
      );
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), _rest, when: 'after the cancel');
    }

    for (final (surface, open) in surfaces) {
      for (final reduced in [false, true]) {
        final motion = reduced ? 'reduced motion' : 'motion on';
        testWidgets(
          'a drag in the uncover frame after the entrance ran out under a '
          'cover starts its scrim from the pose ($surface, $motion)',
          (tester) async {
            await enterUnderCover(tester, open(_Result()), reduced: reduced);
            await expectDragFromRest(tester, reduced: reduced);
          },
        );

        testWidgets(
          'a drag in the frame an animated cover pops starts its scrim from '
          'the pose ($surface, $motion)',
          (tester) async {
            await tester.pumpWidget(
              _app(open: open(_Result()), reduceMotion: reduced),
            );
            await tester.tap(find.text('Open'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 60));
            tester
                .state<NavigatorState>(find.byType(Navigator))
                .push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ColoredBox(color: Color(0xFF000000)),
                  ),
                );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 600));
            expect(
              find.byKey(_scrimKey, skipOffstage: false),
              findsNothing,
              reason: 'the barrier unmounts under an opaque route',
            );
            tester.state<NavigatorState>(find.byType(Navigator)).pop();
            await expectDragFromRest(tester, reduced: reduced);
          },
        );

        testWidgets(
          'a drag in the uncover frame of an entrance still running starts '
          'its scrim from the pose ($surface, $motion)',
          (tester) async {
            Future<Map<String, double>> dragInFrame({
              required bool covered,
            }) async {
              await tester.tap(find.text('Open'));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 40));
              if (covered) {
                // The cover freezes the report at 40ms; the entrance runs on
                // 30ms more under it.
                await _coverThrough(
                  tester,
                  () => tester.pump(const Duration(milliseconds: 30)),
                );
              } else {
                await tester.pump(const Duration(milliseconds: 30));
              }
              await backGesture(tester, 'startBackGesture');
              return _pose(tester);
            }

            await tester.pumpWidget(
              _app(open: open(_Result()), reduceMotion: reduced),
            );
            final twin = await dragInFrame(covered: false);
            expect(twin['opacity'], inExclusiveRange(0, 1));
            // Close the twin's surface and open a fresh one, so the covered
            // input runs the same entrance as the twin did.
            await backGesture(tester, 'cancelBackGesture');
            await tester.pumpAndSettle();
            tester.state<NavigatorState>(find.byType(Navigator)).pop();
            await tester.pumpAndSettle();
            expect(find.byType(CloudyModal), findsNothing);
            final covered = await dragInFrame(covered: true);
            expectSamePose(covered, twin, when: 'at the drag start');
            await backGesture(tester, 'cancelBackGesture');
            await tester.pumpAndSettle();
            expectSamePose(_pose(tester), _rest, when: 'after the cancel');
          },
        );

        testWidgets(
          'a drag in the uncover frame mid-spring-back starts its scrim '
          'from the pose ($surface, $motion)',
          (tester) async {
            await _open(
              tester,
              _app(open: open(_Result()), reduceMotion: reduced),
            );
            await _drag(tester, 0.5);
            final cancelled = _pose(tester);
            await backGesture(tester, 'cancelBackGesture');
            // The cover freezes the share at the cancel frame while the
            // spring back runs on under it.
            await _coverThrough(
              tester,
              () => tester.pump(const Duration(milliseconds: 40)),
            );
            await backGesture(tester, 'startBackGesture');
            final shown = _springBackAt(
              cancelled,
              _rest,
              const Duration(milliseconds: 40),
              reduced: reduced,
            );
            expectSamePose(_pose(tester), shown, when: 'at the second start');
            await backGesture(
              tester,
              'updateBackGestureProgress',
              progress: 0.5,
            );
            expectSamePose(
              _pose(tester),
              lerpPose(
                shown,
                reduced ? _reducedEnd : _end,
                (_) => webStandard.transform(0.5),
              ),
              when: 'half way through the second drag',
            );
            await backGesture(tester, 'cancelBackGesture');
            await tester.pumpAndSettle();
            expectSamePose(
              _pose(tester),
              _rest,
              when: 'after the second cancel',
            );
          },
        );
      }
    }

    testWidgets('the back button in the uncover frame starts its exit from '
        'the pose', (tester) async {
      final result = _Result();
      await enterUnderCover(tester, _modal(result), reduced: false);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expectSamePose(_pose(tester), _rest, when: 'on the pop frame');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: _rest,
        to: _end,
        share: exitShare,
        phase: 'exit',
        steps: const [16, 16, 16],
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.count, 1);
    });

    testWidgets('a drag a frame after the uncover starts its scrim from the '
        'pose', (tester) async {
      await enterUnderCover(tester, _modal(_Result()), reduced: false);
      await tester.pump();
      await expectDragFromRest(tester, reduced: false);
    });
  });

  testWidgets('no blur anywhere in the preview', (tester) async {
    await _open(tester, _app(open: _modal(_Result())));
    await _drag(tester, 0.5);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(ImageFiltered), findsNothing);
    bool blurs(String source) =>
        source.contains('ImageFilter.blur') ||
        source.contains('BackdropFilter(');
    // The scan's controls: a blur it must flag, a near miss it must pass.
    expect(blurs('filter: ImageFilter.blur(sigmaX: 4)'), isTrue);
    expect(blurs('child: BackdropFilter(filter: f)'), isTrue);
    expect(blurs('// no BackdropFilter here'), isFalse);
    for (final file in [
      'lib/src/modal.dart',
      'lib/src/alert.dart',
      'lib/src/surface.dart',
    ]) {
      expect(blurs(File(file).readAsStringSync()), isFalse, reason: file);
    }
  });
}
