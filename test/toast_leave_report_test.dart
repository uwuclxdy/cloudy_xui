// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyToast.show's onLeave past its own life: a throw from it is reported
// once as the app's and leaves the stack whole, a stack removed with a toast
// up runs it once, after the frame, where the app may set state, and a show
// dismissed in the same locked frame never shows and leaves once.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));

class _Host extends StatefulWidget {
  /// Constructs the host.
  // ignore: unnecessary_type_name_in_constructor
  const _Host({required this.onPage});

  final void Function(BuildContext page, _HostState host) onPage;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool stack = true;
  int builds = 0;

  void rebuild() => setState(() => builds++);

  void dropStack() => setState(() => stack = false);

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
    builder: (context, child) =>
        stack ? CloudyToastStack(child: child!) : child!,
    home: Builder(
      builder: (page) {
        widget.onPage(page, this);
        return const SizedBox.expand();
      },
    ),
  );
}

void main() {
  testWidgets("a throwing onLeave is reported once as the app's, and the "
      'stack goes on', (tester) async {
    late BuildContext page;
    await tester.pumpWidget(_Host(onPage: (context, _) => page = context));
    final reported = <FlutterErrorDetails>[];
    final prior = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      CloudyToast.show(
        page,
        title: 'Busy',
        message: 'Switching account.',
        onLeave: () => throw StateError('app bug'),
      );
      await tester.pumpAndSettle();
      await tester.tap(_close);
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = prior;
    }
    expect(reported, hasLength(1));
    expect(reported.single.exception, isA<StateError>());
    expect(reported.single.library, 'cloudy_xui');
    expect(find.byType(CloudyToast), findsNothing);
    var left = 0;
    CloudyToast.show(
      page,
      title: 'Next',
      message: 'Still showing.',
      onLeave: () => left++,
    );
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsOneWidget);
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(left, 1);
  });

  testWidgets('a stack removed with a toast up runs its onLeave once, after '
      'the frame, where it may set state', (tester) async {
    late BuildContext page;
    late _HostState host;
    await tester.pumpWidget(
      _Host(
        onPage: (context, state) {
          page = context;
          host = state;
        },
      ),
    );
    var left = 0;
    CloudyToast.show(
      page,
      title: 'Busy',
      message: 'Switching account.',
      onLeave: () {
        left++;
        host.rebuild();
      },
    );
    await tester.pumpAndSettle();
    host.dropStack();
    await tester.pump();
    expect(find.byType(CloudyToastStack), findsNothing);
    expect(left, 1);
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(host.builds, 1, reason: "the app's setState took");
    await tester.pump(const Duration(seconds: 6));
    expect(left, 1, reason: 'never twice, the 5000ms timer gone');
  });

  testWidgets('a show and its dismiss from one page dispose show nothing and '
      'leave once', (tester) async {
    var mounted = true;
    late StateSetter swap;
    var left = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: StatefulBuilder(
          builder: (context, setState) {
            swap = setState;
            return mounted
                ? _ShowThenDismiss(onLeave: () => left++)
                : const SizedBox.expand();
          },
        ),
      ),
    );
    swap(() => mounted = false);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(left, 1);
    await tester.pump();
    expect(find.byType(CloudyToast), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyToast), findsNothing);
    expect(left, 1, reason: 'never twice');
  });
}

/// A page whose dispose shows a toast and dismisses it at once.
class _ShowThenDismiss extends StatefulWidget {
  /// Constructs the page.
  // ignore: unnecessary_type_name_in_constructor
  const _ShowThenDismiss({required this.onLeave});

  final VoidCallback onLeave;

  @override
  State<_ShowThenDismiss> createState() => _ShowThenDismissState();
}

class _ShowThenDismissState extends State<_ShowThenDismiss> {
  late BuildContext _navigator;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The page's own context dies with it; show from the navigator's.
    _navigator = Navigator.of(context).context;
  }

  @override
  void dispose() {
    CloudyToast.show(
      _navigator,
      title: 'Busy',
      message: 'Switching account.',
      onLeave: widget.onLeave,
    )();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
