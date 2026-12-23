// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast stack clears the tab bar where the bar really is on screen: 24
// above its top edge whatever sits between the page and the stack (a strip
// below the navigator, a SafeArea), and only while that bar is the one the
// user sees (a covered nested navigator or an offstage IndexedStack page lifts
// nothing). A change of lift moves the toasts over time from where they stand,
// and snaps under reduced motion. A dismiss called from a page's dispose still
// takes the toast away and runs onLeave once.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';

/// `sizeWindow`'s default window height.
const double _height = 844;

final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));

double _toastBottom(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyToast)).bottom;

double _barTop(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyTabBar)).top;

/// No frame of [samples] moves the toast more than a third of [travel]: a
/// rise to clear a bar plays over time, never as a hard cut.
void _expectNoJump(List<double> samples, double travel) {
  expect(travel.abs(), greaterThan(1), reason: 'the toast had to move');
  for (var i = 1; i < samples.length; i++) {
    expect(
      (samples[i] - samples[i - 1]).abs(),
      lessThanOrEqualTo(travel.abs() / 3),
      reason: 'frame $i: $samples',
    );
  }
}

/// A tab bar page recording its picks and the context to show from.
class _BarPage {
  final picks = <int>[];
  BuildContext? context;

  Widget build() => CloudyScaffold(
    tabBar: CloudyTabBar(
      items: tabItems,
      selectedIndex: 0,
      onSelected: picks.add,
    ),
    body: Builder(
      builder: (context) {
        this.context = context;
        return const SizedBox.expand();
      },
    ),
  );
}

Future<VoidCallback> _show(
  WidgetTester tester,
  BuildContext context, {
  VoidCallback? onLeave,
}) async {
  final dismiss = CloudyToast.show(
    context,
    title: 'Busy',
    message: 'Switching account.',
    onLeave: onLeave,
  );
  await tester.pumpAndSettle();
  return dismiss;
}

void main() {
  for (final (name, wrap) in <(String, Widget Function(Widget))>[
    (
      'a strip below the navigator',
      (child) => Column(
        children: [
          Expanded(child: child),
          const SizedBox(height: 64),
        ],
      ),
    ),
    ('a SafeArea around the navigator', (child) => SafeArea(child: child)),
  ]) {
    testWidgets('with $name the toast sits 24 above the bar and the bar keeps '
        'its taps', (tester) async {
      sizeWindow(tester);
      final page = _BarPage();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => CloudyToastStack(child: wrap(child!)),
          home: page.build(),
        ),
      );
      await tester.pumpAndSettle();
      final dismiss = await _show(tester, page.context!);
      expect(_toastBottom(tester), _barTop(tester) - CloudySpace.s6);
      await tester.tap(find.text('Inbox'));
      await tester.pump();
      expect(page.picks, [1], reason: 'the bar under the toast takes its tap');
      dismiss();
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'a tab bar page in a nested navigator covered by a root route lifts '
    'nothing',
    (tester) async {
      sizeWindow(tester);
      final page = _BarPage();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => CloudyToastStack(child: child!),
          home: Navigator(
            onGenerateRoute: (_) =>
                PageRouteBuilder<void>(pageBuilder: (_, _, _) => page.build()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      BuildContext? covering;
      Navigator.of(page.context!, rootNavigator: true).push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => Builder(
            builder: (context) {
              covering = context;
              return const ColoredBox(color: Color(0xFF000000));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final dismiss = await _show(tester, covering!);
      expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
      dismiss();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('an offstage IndexedStack tab bar page lifts nothing over the '
      'page on show', (tester) async {
    sizeWindow(tester);
    final page = _BarPage();
    BuildContext? shown;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: IndexedStack(
          index: 1,
          children: [
            page.build(),
            CloudyScaffold(
              body: Builder(
                builder: (context) {
                  shown = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final dismiss = await _show(tester, shown!);
    expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
    dismiss();
    await tester.pumpAndSettle();
  });

  for (final reduce in [false, true]) {
    testWidgets(
      reduce
          ? 'under reduced motion a change of lift snaps'
          : 'a change of lift moves the toast over time, and a reversal '
                'mid-move carries on from where it stands',
      (tester) async {
        sizeWindow(tester);
        final page = _BarPage();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            builder: (context, child) => CloudyToastStack(
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(disableAnimations: reduce),
                child: child!,
              ),
            ),
            home: page.build(),
          ),
        );
        await tester.pumpAndSettle();
        final dismiss = await _show(tester, page.context!);
        final lifted = _toastBottom(tester);
        const floor = _height - osBottom - CloudySpace.s6;
        Navigator.of(page.context!).push(
          PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xFF000000)),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        if (reduce) {
          expect(_toastBottom(tester), floor);
        } else {
          final samples = <double>[];
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            samples.add(_toastBottom(tester));
          }
          expect(
            samples.where((b) => b > lifted && b < floor),
            isNotEmpty,
            reason: 'the toast passes between the two offsets: $samples',
          );
          final before = _toastBottom(tester);
          expect(before, lessThan(floor), reason: 'still moving');
          // The bar is back at once (an unanimated pop): the rise carries on
          // from where the toast stands, over time, never in one frame (the
          // bar keeps its taps under it meanwhile, toast_clearance_test).
          Navigator.of(page.context!).pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));
          final travel = before - lifted;
          expect(
            (before - _toastBottom(tester)).abs(),
            lessThanOrEqualTo(travel / 3),
            reason: 'the rise starts from the pose on screen',
          );
          await tester.pumpAndSettle();
          expect(_toastBottom(tester), lifted);
        }
        dismiss();
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets('a dismiss from a page dispose takes the toast away and leaves '
      'once', (tester) async {
    var left = 0;
    var mounted = true;
    late StateSetter swap;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: StatefulBuilder(
          builder: (context, setState) {
            swap = setState;
            return mounted
                ? _DismissOnDispose(onLeave: () => left++)
                : const SizedBox.expand();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsOneWidget);
    swap(() => mounted = false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(CloudyToast), findsNothing);
    expect(left, 1);
  });

  testWidgets('a tab bar page pushed over a page without one: the toast rises '
      'over time to 24 above the arriving bar', (tester) async {
    sizeWindow(tester);
    final bar = _BarPage();
    BuildContext? first;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: CloudyScaffold(
          body: Builder(
            builder: (context) {
              first = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final dismiss = await _show(tester, first!);
    final samples = <double>[_toastBottom(tester)];
    Navigator.of(first!)
        .push(MaterialPageRoute<void>(builder: (_) => bar.build()));
    await tester.pump();
    for (var i = 0; i < 60; i++) {
      samples.add(_toastBottom(tester));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    final lifted = _barTop(tester) - CloudySpace.s6;
    expect(_toastBottom(tester), closeTo(lifted, 0.01));
    _expectNoJump(samples, samples.first - lifted);
    dismiss();
    await tester.pumpAndSettle();
  });

  testWidgets('a text size change: the toast rises over time to 24 above the '
      'grown bar', (tester) async {
    sizeWindow(tester);
    final page = _BarPage();
    var scale = 1.0;
    late StateSetter rescale;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => CloudyToastStack(
          child: StatefulBuilder(
            builder: (context, setState) {
              rescale = setState;
              return MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              );
            },
          ),
        ),
        home: page.build(),
      ),
    );
    await tester.pumpAndSettle();
    final dismiss = await _show(tester, page.context!);
    final samples = <double>[_toastBottom(tester)];
    rescale(() => scale = 1.6);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      samples.add(_toastBottom(tester));
    }
    await tester.pumpAndSettle();
    final lifted = _barTop(tester) - CloudySpace.s6;
    expect(_toastBottom(tester), closeTo(lifted, 0.01));
    expect(lifted, lessThan(samples.first), reason: 'the bar grew');
    _expectNoJump(samples, samples.first - lifted);
    dismiss();
    await tester.pumpAndSettle();
  });

  testWidgets('a show from a page dispose shows the toast without an error', (
    tester,
  ) async {
    var mounted = true;
    late StateSetter swap;
    var left = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: StatefulBuilder(
          builder: (context, setState) {
            swap = setState;
            return mounted
                ? _ShowOnDispose(onLeave: () => left++)
                : const SizedBox.expand();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    swap(() => mounted = false);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(left, 1);
  });

  testWidgets('the close leaves only after its exit', (tester) async {
    var left = 0;
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    await _show(tester, page, onLeave: () => left++);
    await tester.tap(_close);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byType(CloudyToast), findsOneWidget);
    expect(left, 0);
    await tester.pumpAndSettle();
    expect(left, 1);
  });
}

/// A page that keeps the stack's state and shows a toast in its dispose.
class _ShowOnDispose extends StatefulWidget {
  /// Constructs the page.
  // ignore: unnecessary_type_name_in_constructor
  const _ShowOnDispose({required this.onLeave});

  final VoidCallback onLeave;

  @override
  State<_ShowOnDispose> createState() => _ShowOnDisposeState();
}

class _ShowOnDisposeState extends State<_ShowOnDispose> {
  late BuildContext _stackContext;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The page's own context dies with it; show from the navigator's.
    _stackContext = Navigator.of(context).context;
  }

  @override
  void dispose() {
    CloudyToast.show(
      _stackContext,
      title: 'Done',
      message: 'Switched account.',
      onLeave: widget.onLeave,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// A page that shows a toast on mount and dismisses it in its dispose.
class _DismissOnDispose extends StatefulWidget {
  /// Constructs the page.
  // ignore: unnecessary_type_name_in_constructor
  const _DismissOnDispose({required this.onLeave});

  final VoidCallback onLeave;

  @override
  State<_DismissOnDispose> createState() => _DismissOnDisposeState();
}

class _DismissOnDisposeState extends State<_DismissOnDispose> {
  VoidCallback? _dismiss;

  @override
  void initState() {
    super.initState();
    // Shown after the first frame: the stack takes no new toast mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _dismiss = CloudyToast.show(
        context,
        title: 'Busy',
        message: 'Switching account.',
        onLeave: widget.onLeave,
      );
    });
  }

  @override
  void dispose() {
    _dismiss?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
