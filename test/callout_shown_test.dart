// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCallout.shown and the one leave clock: a strip arrives on its first
// frame (it grows from 0 and fades in: the web's ease-out over --dur-near,
// Android's fast spring for the growth); shown: false plays `callout-out`
// (the web's standard curve over --dur-out-near, a 4px rise) and then folds
// the height (the standard curve over --dur-far, Android's standard
// spring); a flip turns around from the pose on screen; reduced motion keeps
// the fades and snaps the height. A × release and shown: false share the
// clock: the exit plays once, the dismissal is delivered once, and from the
// frame the leave starts no new touch, ring tap, key or screen-reader action
// reaches the controls, while a press already down completes until the fold
// ends. Every number is the web's token or the M3 spring's closed form
// (test/helpers/spring_oracle.dart), never the package's helper.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const _condition = 'Could not check for missed messages';

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
  double width = 393,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => CloudyHitAreaRouter(child: child!),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        size: Size(width, 900),
        disableAnimations: reduce || MediaQuery.of(context).disableAnimations,
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

int _retries = 0;

CloudyCallout _strip({bool shown = true, bool pageNotice = false}) =>
    CloudyCallout(
      key: const ValueKey('strip'),
      strip: true,
      variant: CloudyCalloutVariant.warning,
      body: _condition,
      shown: shown,
      pageNotice: pageNotice,
      actions: [
        CloudyButton(
          key: const ValueKey('retry'),
          label: 'Retry',
          onPressed: () => _retries++,
        ),
      ],
    );

CloudyCallout _plain({bool shown = true}) => CloudyCallout(
  key: const ValueKey('plain'),
  title: 'Your card expires in 6 days',
  body: 'Runs keep going until 7 september, then queue.',
  shown: shown,
);

final Finder _band = find.byKey(const ValueKey('cloudyCalloutBody'));
final Finder _fold = find.byKey(const ValueKey('cloudyCalloutFold'));
final Finder _close = find.byKey(const ValueKey('cloudyCalloutClose'));
final Finder _retry = find.byKey(const ValueKey('retry'));

/// The pose on screen: the exit's fade and rise, and the fold's height. A
/// folded callout reads no fold.
Map<String, double> _pose(WidgetTester tester) => {
  'opacity': tester
      .widget<Opacity>(
        find.ancestor(of: _band, matching: find.byType(Opacity)).first,
      )
      .opacity,
  'rise': tester
      .widget<Transform>(
        find.ancestor(of: _band, matching: find.byType(Transform)).first,
      )
      .transform
      .getTranslation()
      .y,
  'height': tester.getSize(_fold).height,
};

/// The exit: the fade and the rise on the web's standard curve over
/// --dur-out-near; the height holds.
double _exitShare(String key, Duration elapsed) =>
    key == 'height' ? 0 : exitShare(key, elapsed);

/// The fold: the height on Android's standard spring, else the web's
/// standard curve over --dur-far; the fade and the rise hold.
double Function(String, Duration) _foldShare(TargetPlatform platform) =>
    (key, elapsed) {
      if (key != 'height') return 0;
      if (platform == TargetPlatform.android) {
        return springAt(m3Default, elapsed);
      }
      final t = elapsed.inMicroseconds / CloudyMotion.far.inMicroseconds;
      return webStandard.transform(t.clamp(0, 1));
    };

/// The arrival, from wherever the pose stands.
double Function(String, Duration) _arrivalShare(TargetPlatform platform) =>
    entranceShare(platform, standard: const {});

const List<TargetPlatform> _motion = [
  TargetPlatform.macOS,
  TargetPlatform.android,
];

SemanticsNode _root(WidgetTester tester) =>
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;

/// Every live region in the tree and its label.
Map<int, String> _liveRegions(WidgetTester tester) {
  final out = <int, String>{};
  void walk(SemanticsNode n) {
    if (n.flagsCollection.isLiveRegion) out[n.id] = n.label;
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(_root(tester));
  return out;
}

/// The node of the semantics tree labelled [label], or null.
SemanticsNode? _node(WidgetTester tester, String label) {
  SemanticsNode? found;
  void walk(SemanticsNode n) {
    if (n.label == label) found = n;
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(_root(tester));
  return found;
}

/// Sends a screen reader's tap to node [id] through the engine's path.
void _readerTap(WidgetTester tester, int id) =>
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: id,
      ),
    );

/// A dismissible callout whose [onDismiss] the test chooses, its `shown`
/// the host's.
class _Host extends StatefulWidget {
  /// Constructs the host.
  // ignore: unnecessary_type_name_in_constructor
  const _Host({required this.onDismiss, this.shown = true, super.key});

  final void Function(_HostState host) onDismiss;
  final bool shown;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late bool shown = widget.shown;

  void show({required bool shown}) => setState(() => this.shown = shown);

  @override
  Widget build(BuildContext context) => CloudyCallout(
    title: 'Your card expires in 6 days',
    body: 'Runs keep going until 7 september, then queue.',
    variant: CloudyCalloutVariant.warning,
    shown: shown,
    onDismiss: () => widget.onDismiss(this),
    dismissLabel: 'Dismiss the card notice',
  );
}

void main() {
  setUp(() => _retries = 0);

  group('#9 the arrival', () {
    for (final platform in _motion) {
      testWidgets('a strip grows from 0 and fades in on its first frame '
          '(${platform.name})', (tester) async {
        await tester.pumpWidget(_app(_strip(), platform: platform));
        const from = {'opacity': 0.0, 'rise': 0.0, 'height': 0.0};
        expectSamePose(_pose(tester), from, when: 'on the mount frame');
        await tester.pump();
        await expectPoseRun(
          tester,
          () => _pose(tester),
          from: from,
          to: const {'opacity': 1, 'rise': 0, 'height': 36},
          share: _arrivalShare(platform),
          phase: 'arrival',
        );
        await tester.pumpAndSettle();
        expectSamePose(_pose(tester), const {
          'opacity': 1,
          'rise': 0,
          'height': 36,
        }, when: 'settled');
      });

      testWidgets('a stacked strip arriving moves the one below with it '
          '(${platform.name})', (tester) async {
        Widget stack({required bool shown}) => _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _strip(shown: shown),
              const CloudyCallout(
                key: ValueKey('below'),
                strip: true,
                body: 'A long message did not load',
              ),
            ],
          ),
          platform: platform,
        );
        await tester.pumpWidget(stack(shown: false));
        await tester.pumpAndSettle();
        final below = find.byKey(const ValueKey('below'));
        expect(tester.getTopLeft(below).dy, 0);
        await tester.pumpWidget(stack(shown: true));
        await tester.pump();
        await expectPoseRun(
          tester,
          () => {'y': tester.getTopLeft(below).dy},
          from: const {'y': 0},
          to: const {'y': 36},
          share: (key, elapsed) => _arrivalShare(platform)('height', elapsed),
          phase: 'arrival',
        );
      });
    }

    testWidgets('a callout that is no strip stands on its first frame', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_plain()));
      expect(_pose(tester)['opacity'], 1);
      expect(_pose(tester)['height'], tester.getSize(_band).height);
    });
  });

  group('#11 shown', () {
    for (final platform in _motion) {
      for (final (form, build) in [('strip', _strip), ('callout', _plain)]) {
        testWidgets('false plays the exit, then folds the $form '
            '(${platform.name})', (tester) async {
          await tester.pumpWidget(_app(build(), platform: platform));
          await tester.pumpAndSettle();
          final standing = _pose(tester);
          final height = standing['height']!;
          expect(standing['opacity'], 1);
          await tester.pumpWidget(
            _app(build(shown: false), platform: platform),
          );
          await tester.pump();
          expectSamePose(_pose(tester), standing, when: 'on the leave frame');
          final exited = {'opacity': 0.0, 'rise': -4.0, 'height': height};
          await expectPoseRun(
            tester,
            () => _pose(tester),
            from: standing,
            to: exited,
            share: _exitShare,
            phase: 'exit',
          );
          // 107ms in: the exit's last ms lands it.
          await tester.pump(const Duration(milliseconds: 1));
          expectSamePose(_pose(tester), exited, when: 'at the exit end');
          await expectPoseRun(
            tester,
            () => _pose(tester),
            from: exited,
            to: const {'opacity': 0, 'rise': -4, 'height': 0},
            share: _foldShare(platform),
            phase: 'fold',
          );
          await tester.pumpAndSettle();
          expect(_fold, findsNothing);
          final key = form == 'strip' ? 'strip' : 'plain';
          expect(tester.getSize(find.byKey(ValueKey(key))).height, 0);
        });
      }

      testWidgets('a flip back mid-exit and mid-fold turns around from the '
          'pose (${platform.name})', (tester) async {
        for (final into in [60, 108 + 60]) {
          await tester.pumpWidget(_app(_strip(), platform: platform));
          await tester.pumpAndSettle();
          await tester.pumpWidget(
            _app(_strip(shown: false), platform: platform),
          );
          await tester.pump();
          await tester.pump(Duration(milliseconds: into));
          final mid = _pose(tester);
          await tester.pumpWidget(_app(_strip(), platform: platform));
          await tester.pump();
          expectSamePose(_pose(tester), mid, when: 'on the flip frame ($into)');
          await expectPoseRun(
            tester,
            () => _pose(tester),
            from: mid,
            to: const {'opacity': 1, 'rise': 0, 'height': 36},
            share: _arrivalShare(platform),
            phase: 'arrival from $into',
          );
          await tester.pumpAndSettle();
          // A fresh tree for the next turn.
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }

    for (final (flags, set) in <(String, void Function(WidgetTester))>[
      ('reduced motion', (_) {}),
      ('remove animations', osRemoveAnimations),
    ]) {
      testWidgets('$flags keeps the fades and snaps the height', (
        tester,
      ) async {
        set(tester);
        await tester.pumpWidget(_app(_strip(), reduce: true));
        // The arrival: whole height on its first frame, the fade kept.
        expect(_pose(tester)['height'], 36);
        expect(_pose(tester)['opacity'], 0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(_pose(tester)['opacity'], inExclusiveRange(0, 1));
        expect(_pose(tester)['height'], 36);
        await tester.pumpAndSettle();
        await tester.pumpWidget(_app(_strip(shown: false), reduce: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 54));
        final mid = _pose(tester);
        expect(mid['opacity'], inExclusiveRange(0, 1));
        expect(mid['rise'], 0);
        expect(mid['height'], 36);
        // The exit's last frame holds the whole height; the next one has
        // none, no fold run between them.
        await tester.pump(const Duration(milliseconds: 54));
        expect(_pose(tester)['height'], 36);
        expect(_pose(tester)['opacity'], 0);
        await tester.pump(const Duration(milliseconds: 1));
        expect(_fold, findsNothing, reason: 'the height snaps at the exit end');
      });
    }
  });

  group('#12 folded', () {
    testWidgets('takes no space, has no node, no focus or tap; a page notice '
        'announces again', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(_strip(pageNotice: true)));
      await tester.pumpAndSettle();
      final before = _liveRegions(tester);
      expect(before.values.single, startsWith(_condition));
      final retry = tester.getCenter(_retry);
      await tester.pumpWidget(_app(_strip(shown: false, pageNotice: true)));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('strip'))).height, 0);
      expect(_liveRegions(tester), isEmpty);
      expect(_node(tester, 'Retry'), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tapAt(retry);
      await tester.pumpAndSettle();
      expect(_retries, 0);
      await tester.pumpWidget(_app(_strip(pageNotice: true)));
      await tester.pumpAndSettle();
      final after = _liveRegions(tester);
      expect(after.values.single, startsWith(_condition));
      expect(
        after.keys.single,
        isNot(before.keys.single),
        reason: 'a new live region, which the bridges announce',
      );
      semantics.dispose();
    });
  });

  group('#15 #18 the input gate', () {
    testWidgets('a press down when the leave starts runs once on its release '
        'while the strip stands; one still down when it folded runs nothing', (
      tester,
    ) async {
      for (final (release, runs) in [
        (const Duration(milliseconds: 40), 1),
        (const Duration(milliseconds: 200), 1),
        (const Duration(seconds: 1), 0),
      ]) {
        _retries = 0;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(_app(_strip()));
        await tester.pumpAndSettle();
        final press = await tester.startGesture(tester.getCenter(_retry));
        await tester.pumpWidget(_app(_strip(shown: false)));
        // The clock's first tick.
        await tester.pump();
        await tester.pump(release);
        await press.up();
        await tester.pumpAndSettle();
        expect(_retries, runs, reason: 'released at $release');
      }
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('from the leave frame a new tap and a ring tap run nothing '
          '(${platform.name})', (tester) async {
        CloudyGlassSupport.debugOverride(available: false);
        addTearDown(CloudyGlassSupport.debugReset);
        await tester.pumpWidget(_app(_strip(), platform: platform));
        await tester.pumpAndSettle();
        final box = tester.getRect(
          find.descendant(
            of: _retry,
            matching: find.byKey(const ValueKey('cloudyButtonBody')),
          ),
        );
        final ring = Offset(box.center.dx, box.bottom + 4);
        await tester.tapAt(ring);
        await tester.pumpAndSettle();
        expect(_retries, 1, reason: 'the ring takes a tap while it stands');
        await tester.pumpWidget(_app(_strip(shown: false), platform: platform));
        for (final at in [box.center, ring]) {
          await tester.tapAt(at);
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(_retries, 1);
        // A flip back takes input again from the arrival's first frame.
        await tester.pumpWidget(_app(_strip(), platform: platform));
        await tester.tapAt(box.center);
        await tester.pump();
        expect(_retries, 2, reason: 'a tap on the arrival frame');
        // The arrival starts from the exit's rise: the ring around where the
        // box stands now.
        final risen = tester.getRect(
          find.descendant(
            of: _retry,
            matching: find.byKey(const ValueKey('cloudyButtonBody')),
          ),
        );
        await tester.tapAt(Offset(risen.center.dx, risen.bottom + 4));
        await tester.pump();
        expect(_retries, 3, reason: 'a ring tap on the next frame');
      });
    }

    testWidgets('a focused action loses focus at the leave and cannot take it '
        'back; its keys run nothing', (tester) async {
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      final focus = Focus.of(
        tester.element(
          find.descendant(of: _retry, matching: find.text('Retry')),
        ),
      )..requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.pumpWidget(_app(_strip(shown: false)));
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(_retries, 0);
    });

    testWidgets("a screen reader's tap runs nothing from the leave frame", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      final id = _node(tester, 'Retry')!.id;
      _readerTap(tester, id);
      await tester.pump();
      expect(_retries, 1);
      await tester.pumpWidget(_app(_strip(shown: false)));
      await tester.pump();
      expect(_node(tester, 'Retry'), isNull);
      _readerTap(tester, id);
      await tester.pump();
      expect(_retries, 1);
      semantics.dispose();
    });
  });

  group('#16 a dismissed callout shown again', () {
    for (final reduce in [false, true]) {
      final how = reduce ? ' under reduced motion' : '';
      testWidgets('dismissed by ×, folded, shown again: it stays and onDismiss '
          'ran once$how', (tester) async {
        var calls = 0;
        final host = GlobalKey<_HostState>();
        await tester.pumpWidget(
          _app(
            _Host(
              key: host,
              onDismiss: (h) {
                calls++;
                h.show(shown: false);
              },
            ),
            reduce: reduce,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(_close);
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(_fold, findsNothing);
        host.currentState!.show(shown: true);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 1));
        expect(_pose(tester)['opacity'], 1);
        expect(_pose(tester)['height'], tester.getSize(_band).height);
        expect(calls, 1);
      });
    }

    testWidgets('a flip back mid-fold after a dismiss stays', (tester) async {
      var calls = 0;
      final host = GlobalKey<_HostState>();
      await tester.pumpWidget(
        _app(
          _Host(
            key: host,
            onDismiss: (h) {
              calls++;
              h.show(shown: false);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_close);
      await tester.pump();
      // The exit's end delivers the dismissal; the fold starts from the
      // next frame and runs 100ms.
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls, 1);
      expect(_pose(tester)['height'], lessThan(tester.getSize(_band).height));
      host.currentState!.show(shown: true);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(_pose(tester)['opacity'], 1);
      expect(calls, 1);
    });

    testWidgets('× tapped during the arrival dismisses once; shown again it '
        'stays', (tester) async {
      var calls = 0;
      final host = GlobalKey<_HostState>();
      await tester.pumpWidget(
        _app(
          _Host(
            key: host,
            shown: false,
            onDismiss: (h) {
              calls++;
              h.show(shown: false);
            },
          ),
        ),
      );
      host.currentState!.show(shown: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(_close);
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(_fold, findsNothing);
      host.currentState!.show(shown: true);
      await tester.pumpAndSettle();
      expect(_pose(tester)['opacity'], 1);
      expect(calls, 1);
    });
  });

  testWidgets('#17 a leave after a finished × exit goes straight to the fold', (
    tester,
  ) async {
    var calls = 0;
    final host = GlobalKey<_HostState>();
    await tester.pumpWidget(_app(_Host(key: host, onDismiss: (_) => calls++)));
    await tester.pumpAndSettle();
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(calls, 1);
    final held = _pose(tester);
    expect(held['opacity'], 0);
    expect(held['rise'], -4);
    host.currentState!.show(shown: false);
    await tester.pump();
    // The clock's first tick.
    await tester.pump();
    expectSamePose(_pose(tester), held, when: 'on the leave frame');
    await expectPoseRun(
      tester,
      () => _pose(tester),
      from: held,
      to: const {'opacity': 0, 'rise': -4, 'height': 0},
      share: _foldShare(TargetPlatform.macOS),
      phase: 'fold',
    );
    expect(calls, 1);
  });

  group('#19 a × held when the leave lands, released at every time', () {
    // When each path's callout still stands: the exit, then the fold.
    final paths = <(String, TargetPlatform, void Function(WidgetTester)?, int)>[
      ('the cubic', TargetPlatform.macOS, null, 108 + 260),
      ('the spring', TargetPlatform.android, null, 108 + 476),
      (
        'Reduce Motion',
        TargetPlatform.iOS,
        (tester) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(reduceMotion: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        },
        108,
      ),
      ('remove animations', TargetPlatform.android, osRemoveAnimations, 108),
    ];
    for (final (name, platform, flag, stands) in paths) {
      testWidgets('on $name', (tester) async {
        CloudyGlassSupport.debugOverride(available: false);
        addTearDown(CloudyGlassSupport.debugReset);
        flag?.call(tester);
        final times = [
          0,
          16,
          50,
          100,
          107,
          109,
          130,
          stands - 40,
          stands - 4,
          stands + 60,
          stands + 600,
        ].where((t) => t >= 0).toSet();
        for (final t in times) {
          var calls = 0;
          final host = GlobalKey<_HostState>();
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            _app(
              _Host(key: host, onDismiss: (_) => calls++),
              platform: platform,
            ),
          );
          await tester.pumpAndSettle();
          final press = await tester.startGesture(tester.getCenter(_close));
          await tester.pump();
          host.currentState!.show(shown: false);
          await tester.pump();
          // The clock's first tick.
          await tester.pump();
          await tester.pump(Duration(milliseconds: t));
          final pastExit = t >= 108;
          await press.up();
          if (t < stands && pastExit) {
            expect(calls, 1, reason: 'released at $t, past the exit: at once');
          }
          await tester.pumpAndSettle();
          expect(calls, t < stands ? 1 : 0, reason: 'released at ${t}ms');
        }
      });
    }
  });

  testWidgets('#21 a callout in a tight slot folds from the height it was laid '
      'out at', (tester) async {
    // A slot taller than the callout forces its height; one shorter caps it.
    for (final (name, slot) in <(String, Widget Function(Widget))>[
      ('tight 90', (c) => SizedBox(height: 90, child: c)),
      (
        'at most 40',
        (c) => ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 40),
          child: c,
        ),
      ),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_app(slot(_plain())));
      await tester.pumpAndSettle();
      final laid = tester.getSize(_band).height;
      expect(laid, name == 'tight 90' ? 90 : 40, reason: name);
      await tester.pumpWidget(_app(slot(_plain(shown: false))));
      await tester.pump();
      await tester.pump(CloudyMotion.outNear);
      expect(tester.getSize(_fold).height, laid, reason: '$name exit end');
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getSize(_band).height, laid, reason: '$name never relaid');
      if (name == 'at most 40') {
        final share = webStandard.transform(16 / 260);
        expect(
          tester.getSize(_fold).height,
          closeTo(laid * (1 - share), 0.01),
          reason: '$name folds from what it was laid out at',
        );
      }
    }
  });
}
