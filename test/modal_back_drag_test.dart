// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// On Android 14+ a back gesture over a dialog a back would close holds the
// dialog at the finger, on its way under the screen's foot: a commit closes it
// as a back does (an alert with its cancel action's value), a cancel brings it
// back. A dialog a back would not close takes no drag, and the drag never
// reaches past the dialog to what lies under it. How it moves on from the
// finger is in overlay_move_test.dart.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';
import 'helpers/pose.dart';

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

/// Text to tap that is no part of the package's, so the dialog has nothing to
/// grow out of and stands at the foot of the screen.
Widget _plain(String label, VoidCallback onTap) =>
    GestureDetector(onTap: onTap, child: Text(label));

/// An app whose text `Open` runs [open] from the home page's context.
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
      child: _plain('Open', () => open(context)),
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

/// How far the card is gone: 0 in its place at the foot of the 600 high
/// screen, 1 when it is out of sight under it.
Map<String, double> _pose(WidgetTester tester, {Finder? within}) {
  final panel = find.byKey(const ValueKey('cloudyModalPanel'));
  final card = tester.getRect(
    within == null ? panel : find.ancestor(of: within, matching: panel),
  );
  final place = 600 - 8 - card.height;
  return {'gone': (card.top - place) / (600 - place)};
}

/// The pose under a finger that has gone [progress] of its gesture: the whole
/// of it is two fifths of the way out.
Map<String, double> _exitAt(Map<String, double> rest, double progress) => {
  'gone': rest['gone']! + (1 - rest['gone']!) * 0.4 * progress,
};

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('a dismissible modal', () {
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

    testWidgets('a commit at the end of the drag closes it', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _modal(result)));
      final rest = _pose(tester);
      await _drag(tester, 1);
      expectSamePose(_pose(tester), _exitAt(rest, 1), when: 'at the end');
      await backGesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyModal), findsNothing);
      expect(result.done, isTrue);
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
                  _plain(
                    'More',
                    () async => top.land(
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
        _exitAt(topRest, 0.5),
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
      expect(_pose(tester)['gone'], greaterThan(0), reason: 'the drag runs');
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
      expect(_pose(tester)['gone'], greaterThan(0), reason: 'the drag runs');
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
      expect(_pose(tester)['gone'], 0);
      expect(result.done, isFalse);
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
            child: _plain(
              'Open',
              () async => result.land(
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
      expect(_pose(tester)['gone'], greaterThan(0), reason: 'the drag runs');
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
      expect(_pose(tester)['gone'], 0);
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
        expect(find.byKey(const ValueKey('cloudyModalPanel')), findsOneWidget);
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
      expect(find.byKey(const ValueKey('cloudyModalPanel')), findsNothing);
      expect(result.value, 'cancel');
      expect(result.count, 1);
    });

    testWidgets('a cancelled drag leaves it open; the back button then runs '
        'the cancel action', (tester) async {
      final result = _Result();
      await _open(tester, _app(open: _alert(result)));
      await _drag(tester, 0.5);
      expect(_pose(tester)['gone'], greaterThan(0), reason: 'the drag runs');
      await backGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(result.done, isFalse);
      expect(_pose(tester)['gone'], 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(result.value, 'cancel');
      expect(result.count, 1);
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
      'lib/src/dialog_route.dart',
      'lib/src/dialog_parts.dart',
      'lib/src/alert.dart',
      'lib/src/surface.dart',
      'lib/src/overlay_route.dart',
      'lib/src/sheet.dart',
    ]) {
      expect(blurs(File(file).readAsStringSync()), isFalse, reason: file);
    }
  });
}
