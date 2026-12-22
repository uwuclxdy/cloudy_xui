// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert's edges beside alert_test.dart: a pop from outside the
// drawn alert reads null, the keyboard reaches its buttons with Escape still
// cancelling and focus going back to the opener, the call waiting on the
// glass probe, a caller gone before the probe answered, a failed present,
// the theme and tint Apple's alert is sent, a screen reader's order through
// the stacked actions, Tab scrolling a stacked action past the height cap
// into view, a wrapping action's height at a large text size and its dry
// baseline, a bad reply's report by its words, and a probe failing with an
// Error.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _channel = MethodChannel('cloudy_xui');

const List<CloudyAlertAction<String>> _actions = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// An app whose one button opens the alert; what it resolved to lands in
/// [results].
Widget _app(
  List<String?> results, {
  FocusNode? opener,
  Brightness brightness = Brightness.dark,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Builder(
    builder: (context) => Align(
      alignment: Alignment.topLeft,
      child: CloudyButton(
        label: 'Open',
        focusNode: opener,
        onPressed: () async => results.add(
          await showCloudyAlert<String>(
            context: context,
            title: 'Delete project?',
            message: 'Its 12 files go too.',
            actions: _actions,
          ),
        ),
      ),
    ),
  ),
);

/// A page holding no native family, for opening the alert from its context.
Future<BuildContext> _bare(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
}) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  return context;
}

Future<String?> _alert(BuildContext context) => showCloudyAlert<String>(
  context: context,
  title: 'Delete project?',
  actions: _actions,
);

Iterable<MethodCall> _presents(GlassNative native) =>
    native.supportCalls.where((c) => c.method == 'presentAlert');

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a pop from outside the alert resolves null, not cancel', (
    tester,
  ) async {
    final results = <String?>[];
    await tester.pumpWidget(_app(results));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    Navigator.pop(tester.element(find.byType(CloudyModal)));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(find.byType(CloudyModal), findsNothing);
  });

  testWidgets('Tab reaches the buttons, Escape from one cancels and focus '
      'goes back to the opener', (tester) async {
    final opener = FocusNode();
    addTearDown(opener.dispose);
    final results = <String?>[];
    await tester.pumpWidget(_app(results, opener: opener));
    opener.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opener.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final cancel = find.descendant(
      of: find.byType(CloudyModal),
      matching: find.byWidgetPredicate(
        (w) => w is CloudyButton && w.label == 'Cancel',
      ),
    );
    expect(
      Focus.of(tester.element(find.text('Cancel'))).hasPrimaryFocus,
      isTrue,
      reason: 'the first Tab lands on the first action',
    );
    expect(cancel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(results, ['cancel']);
    expect(opener.hasFocus, isTrue);
  });

  testWidgets('on iOS the call waits for the probe before it picks a path', (
    tester,
  ) async {
    final gate = Completer<void>();
    final native = GlassNative(tester)
      ..supportGate = gate
      ..alertReply = Completer<Object?>()
      ..install();
    final results = <String?>[];
    await tester.pumpWidget(_app(results));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyModal), findsNothing);
    expect(_presents(native), isEmpty);
    gate.complete();
    await tester.pumpAndSettle();
    expect(_presents(native), hasLength(1));
    expect(find.byType(CloudyModal), findsNothing);
    native.alertReply!.complete(1);
    await tester.pumpAndSettle();
    expect(results, ['delete']);
  }, variant: _iOS);

  testWidgets('a caller gone before the probe answered shows nothing', (
    tester,
  ) async {
    final gate = Completer<void>();
    final native = GlassNative(tester)
      ..supportGate = gate
      ..install();
    final results = <String?>[];
    await tester.pumpWidget(_app(results));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    gate.complete();
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(_presents(native), isEmpty);
  }, variant: _iOS);

  testWidgets('a present native refuses reports one error and resolves null', (
    tester,
  ) async {
    CloudyGlassSupport.debugOverride(available: true);
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(_channel, (call) async {
        throw PlatformException(code: 'no-presenter', message: 'nothing up');
      });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    final context = await _bare(tester);
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    final results = <String?>[];
    unawaited(_alert(context).then(results.add));
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(results, [null]);
    expect(reported, hasLength(1));
    expect(reported.single.library, 'cloudy_xui');
    expect(reported.single.exception, isA<PlatformException>());
  }, variant: _iOS);

  // The light theme's deeper sapphire in both themes, the literal so a token
  // swap reds.
  for (final (brightness, tint) in [
    (Brightness.dark, 0xFF004192),
    (Brightness.light, 0xFF004192),
  ]) {
    testWidgets("Apple's alert takes the app's ${brightness.name} theme and "
        'the deeper sapphire', (tester) async {
      final native = GlassNative(tester)
        ..alertReply = Completer<Object?>()
        ..install();
      final context = await _bare(tester, brightness: brightness);
      unawaited(_alert(context));
      await tester.pumpAndSettle();
      final args = _presents(native).single.arguments as Map<Object?, Object?>;
      expect(args['dark'], brightness == Brightness.dark);
      expect(args['tint'], tint);
      expect(args['preferred'], isNull);
      native.alertReply!.complete(0);
      await tester.pumpAndSettle();
    }, variant: _iOS);
  }

  const four = [
    CloudyAlertAction(
      label: 'Cancel',
      value: 'cancel',
      role: CloudyAlertRole.cancel,
    ),
    CloudyAlertAction(label: 'Archive', value: 'archive'),
    CloudyAlertAction(label: 'Export', value: 'export', preferred: true),
    CloudyAlertAction(
      label: 'Delete',
      value: 'delete',
      role: CloudyAlertRole.destructive,
    ),
  ];
  const drawnOrder = ['Archive', 'Export', 'Delete', 'Cancel'];

  testWidgets('a screen reader meets the stacked actions in the order drawn', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final context = await _bare(tester);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        actions: four,
      ),
    );
    await tester.pumpAndSettle();
    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (drawnOrder.contains(node.label)) node.label,
    ];
    expect(order, drawnOrder);
    semantics.dispose();
  });

  testWidgets('past the height cap, Tab onto Cancel scrolls it into view', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(844, 390)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(3.1)),
          child: child!,
        ),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete the project "Quarterly report 2026"?',
        actions: four,
      ),
    );
    await tester.pumpAndSettle();
    final cancel = find.byWidgetPredicate(
      (w) => w is CloudyButton && w.label == 'Cancel',
    );
    final panel = find.byType(CloudyModal);
    expect(
      tester.getRect(cancel).top,
      greaterThan(tester.getRect(panel).bottom),
      reason: 'Cancel starts below the cap',
    );
    for (var i = 0; i < drawnOrder.length; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    expect(
      Focus.of(tester.element(find.text('Cancel'))).hasPrimaryFocus,
      isTrue,
    );
    final shown = tester.getRect(cancel);
    expect(shown.top, greaterThanOrEqualTo(tester.getRect(panel).top));
    expect(shown.bottom, lessThanOrEqualTo(tester.getRect(panel).bottom));
  });

  testWidgets('a one-line action keeps the ladder height at text x2, a '
      'wrapped one grows', (tester) async {
    Future<double> height(Widget child) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Center(child: child),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(CloudyButton)).height;
    }

    final plain = await height(CloudyButton(label: 'Cancel', onPressed: () {}));
    final oneLine = await height(
      SizedBox(
        width: 300,
        child: CloudyButton.wrapping(label: 'Cancel', onPressed: () {}),
      ),
    );
    final wrapped = await height(
      SizedBox(
        width: 300,
        child: CloudyButton.wrapping(
          label: 'Delete the project, its 12 files and every share link',
          onPressed: () {},
        ),
      ),
    );
    expect(oneLine, plain);
    expect(wrapped, greaterThan(plain));
  });

  testWidgets('wrapped actions past the height cap agree with their dry '
      'layout and baseline', (tester) async {
    debugCheckIntrinsicSizes = true;
    addTearDown(() => debugCheckIntrinsicSizes = false);
    tester.view
      ..physicalSize = const Size(390, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final context = await _bare(tester);
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    const label = 'Archive the project, its 12 files and every share link';
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: List.filled(40, 'Every file goes too.').join(' '),
        actions: const [
          CloudyAlertAction(
            label: 'Cancel, keep every file and every link as it is',
            value: 'cancel',
            role: CloudyAlertRole.cancel,
          ),
          CloudyAlertAction(label: '$label 1', value: 'a'),
          CloudyAlertAction(label: '$label 2', value: 'b', preferred: true),
          CloudyAlertAction(
            label: '$label 3',
            value: 'c',
            role: CloudyAlertRole.destructive,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    debugCheckIntrinsicSizes = false;
    expect(errors.map((e) => e.exceptionAsString().split('\n').first), isEmpty);
  });

  // Hand-written from cloudyRepr: a string quoted, a map's keys and strings
  // quoted, anything else as Dart prints it.
  for (final (bad, shown) in <(Object, String)>[
    (4, '4'),
    (-1, '-1'),
    ('1', '"1"'),
    (1.0, '1.0'),
    ({'index': 1}, '{"index": 1}'),
  ]) {
    testWidgets("a reply naming no action ($shown) reports it by Apple's "
        'alert and its payload', (tester) async {
      final native = GlassNative(tester)
        ..alertReply = Completer<Object?>()
        ..install();
      final context = await _bare(tester);
      final results = <String?>[];
      unawaited(_alert(context).then(results.add));
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      native.alertReply!.complete(bad);
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(results, [null]);
      expect(
        reported.single.exception.toString(),
        'FormatException: presentAlert replied $shown, not the index of one '
        'of its 2 actions',
      );
      expect(
        reported.single.context.toString(),
        "while reading the action picked in Apple's alert; it resolves to "
        'null',
      );
    }, variant: _iOS);
  }

  // Apple's alert draws a whitespace message as a blank line under a
  // left-aligned title, as it draws text (iOS 27.0 simulator).
  testWidgets('a whitespace message keeps its body', (tester) async {
    final context = await _bare(tester);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: '   ',
        actions: _actions,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cloudyModalBody')), findsOneWidget);
  });

  testWidgets("a whitespace message reaches Apple's alert as sent", (
    tester,
  ) async {
    final native = GlassNative(tester)
      ..alertReply = Completer<Object?>()
      ..install();
    final context = await _bare(tester);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: 'Delete project?',
        message: '   ',
        actions: _actions,
      ),
    );
    await tester.pumpAndSettle();
    final args = _presents(native).single.arguments as Map<Object?, Object?>;
    expect(args['message'], '   ');
    native.alertReply!.complete(0);
    await tester.pumpAndSettle();
  }, variant: _iOS);

  testWidgets('a probe that fails with an Error is reported once and the '
      'alert still shows ours', (tester) async {
    addTearDown(() {
      debugCloudyGlassBinding = null;
      debugCloudyEngineSend = null;
    });
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);
    final replies = <ui.PlatformMessageResponseCallback?>[];
    debugCloudyGlassBinding = () => false;
    debugCloudyEngineSend = (name, data, reply) => replies.add(reply);
    cloudyStartGlassProbe();
    // A success envelope holding a string whose 5 bytes never come: the
    // codec reads past the end, a RangeError.
    replies.single!(ByteData.sublistView(Uint8List.fromList([0, 7, 5])));
    await tester.pump();
    debugCloudyGlassBinding = null;
    final context = await _bare(tester);
    Object? thrown;
    unawaited(
      _alert(context).then<void>((_) {}, onError: (Object e) => thrown = e),
    );
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(thrown, isNull);
    expect(find.byType(CloudyModal), findsOneWidget);
    expect(reported.single.exception, isA<RangeError>());
    expect(reported.single.library, 'cloudy_xui');
  }, variant: _iOS);

  // A probe replaced while it waits: its Exception (the engine answering
  // nothing) stays silent, as the base had it; an Error goes to the zone that
  // started the probe, never the process-wide report hook, which fails
  // whichever test runs when the reply lands.
  for (final (name, envelope, outcome) in <(String, ByteData?, String)>[
    ('an Exception', null, 'reports nothing'),
    (
      'an Error',
      ByteData.sublistView(Uint8List.fromList([0, 7, 5])),
      'goes to the zone that started it',
    ),
  ]) {
    testWidgets('a replaced probe failing with $name $outcome', (tester) async {
      addTearDown(() {
        debugCloudyGlassBinding = null;
        debugCloudyEngineSend = null;
      });
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = previous);
      final starter = <Object>[];
      final replies = <ui.PlatformMessageResponseCallback?>[];
      debugCloudyGlassBinding = () => false;
      debugCloudyEngineSend = (name, data, reply) => replies.add(reply);
      runZonedGuarded(cloudyStartGlassProbe, (error, _) => starter.add(error));
      await CloudyGlassSupport.debugReset();
      replies.single!(envelope);
      await tester.pump();
      FlutterError.onError = previous;
      expect(reported, isEmpty);
      expect(
        starter.map((error) => error.runtimeType),
        envelope == null ? isEmpty : [RangeError],
      );
    }, variant: _iOS);
  }

  // Apple's alert draws a whitespace title as a blank title line over the
  // message, as it draws text, and an empty one as none (iOS 27.0 simulator).
  testWidgets('a whitespace title is a title', (tester) async {
    final context = await _bare(tester);
    unawaited(
      showCloudyAlert<String>(
        context: context,
        title: '   ',
        message: 'Its 12 files go too.',
        actions: _actions,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cloudyModalHead')), findsOneWidget);
  });
}
