// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyToast.show's onLeave: it runs once, when the toast is gone from the
// screen, whatever sent it away, never while its way out still plays. A throw
// from it is reported as the app's, a stack that goes takes its toasts along,
// and a page may show or dismiss one from its dispose.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _page = ValueKey('page');

/// The app: with or without the stack, and a page that can be swapped.
class _App extends StatefulWidget {
  const new({super.key});

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  bool stack = true;
  int builds = 0;

  void change(VoidCallback how) => setState(how);

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme(),
    builder: (context, child) =>
        stack ? CloudyToastStack(child: child!) : child!,
    // The same route throughout: only what is on the page changes.
    home: ListenableBuilder(
      listenable: _homes,
      builder: (context, _) =>
          _homes.value ?? const SizedBox.expand(key: _page),
    ),
  );
}

/// What is on the page; null for an empty one.
final ValueNotifier<Widget?> _homes = ValueNotifier(null);

BuildContext _context(WidgetTester tester) => tester.element(find.byKey(_page));

Future<void> _fling(WidgetTester tester) =>
    tester.fling(find.byType(CloudyToast), const Offset(80, 0), 1500);

void main() {
  tearDown(() => _homes.value = null);

  testWidgets('it runs once, after the way out, whatever sent the toast away', (
    tester,
  ) async {
    await tester.pumpWidget(const _App());
    var left = 0;
    late VoidCallback dismiss;
    for (final (what, send) in <(String, Future<void> Function())>[
      ('its time', () => tester.pump(const Duration(milliseconds: 5000))),
      ('the dismiss', () async => dismiss()),
      ('a finger', () => _fling(tester)),
    ]) {
      left = 0;
      dismiss = CloudyToast.show(
        _context(tester),
        title: 'Busy',
        onLeave: () => left++,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(left, 0, reason: what);
      await send();
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(CloudyToast), findsOneWidget, reason: what);
      expect(left, 0, reason: '$what: its way out still plays');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyToast), findsNothing, reason: what);
      expect(left, 1, reason: what);
      dismiss();
      await tester.pump(const Duration(seconds: 6));
      expect(left, 1, reason: '$what: never twice');
    }
    // Sent away before anybody saw it: it has no way out.
    CloudyToast.show(_context(tester), title: 'Busy', onLeave: () => left++)();
    expect(left, 2);
    await tester.pump();
    expect(find.byType(CloudyToast), findsNothing);
  });

  testWidgets("a throw from it is reported once as the app's, and the stack "
      'goes on', (tester) async {
    await tester.pumpWidget(const _App());
    final reported = <FlutterErrorDetails>[];
    final prior = FlutterError.onError;
    var left = 0;
    FlutterError.onError = reported.add;
    try {
      CloudyToast.show(
        _context(tester),
        title: 'Busy',
        onLeave: () => throw StateError('app bug'),
      );
      // The same words again: the second caller still hears of it.
      CloudyToast.show(
        _context(tester),
        title: 'Busy',
        onLeave: () => left++,
      )();
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = prior;
    }
    expect(reported.single.exception, isA<StateError>());
    expect(reported.single.library, 'cloudy_xui');
    expect(left, 1);
    CloudyToast.show(_context(tester), title: 'Next', onLeave: () => left++)();
    expect(left, 2);
  });

  testWidgets(
    'a stack that goes with a toast up runs it once, after the frame, '
    'where the app may set state',
    (tester) async {
      final app = GlobalKey<_AppState>();
      await tester.pumpWidget(_App(key: app));
      var left = 0;
      CloudyToast.show(
        _context(tester),
        title: 'Busy',
        onLeave: () {
          left++;
          app.currentState!.change(() => app.currentState!.builds++);
        },
      );
      await tester.pumpAndSettle();
      app.currentState!.change(() => app.currentState!.stack = false);
      await tester.pump();
      expect(find.byType(CloudyToastStack), findsNothing);
      expect(left, 1);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 6));
      expect(left, 1, reason: 'never twice, its clock is gone');
    },
  );

  testWidgets(
    'a page that shows one, dismisses one, or both, from its dispose',
    (tester) async {
      await tester.pumpWidget(const _App());
      // From the navigator's context: the page's own dies with it.
      final context = Navigator.of(_context(tester)).context;
      var left = 0;
      VoidCallback show() =>
          CloudyToast.show(context, title: 'Busy', onLeave: () => left++);
      Future<void> disposing(VoidCallback act) async {
        _homes.value = _Disposing(act);
        await tester.pump();
        _homes.value = const SizedBox.expand(key: _page);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      late VoidCallback dismiss;
      await disposing(() => dismiss = show());
      await tester.pumpAndSettle();
      expect(find.byType(CloudyToast), findsOneWidget);
      await disposing(() => dismiss());
      await tester.pumpAndSettle();
      expect(find.byType(CloudyToast), findsNothing);
      expect(left, 1);
      await disposing(() => show()());
      expect(left, 2);
      await tester.pump(const Duration(seconds: 6));
      expect(find.byType(CloudyToast), findsNothing);
      expect(left, 2);
    },
  );
}

class _Disposing extends StatefulWidget {
  const new(this.act);

  final VoidCallback act;

  @override
  State<_Disposing> createState() => _DisposingState();
}

class _DisposingState extends State<_Disposing> {
  @override
  void dispose() {
    widget.act();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
