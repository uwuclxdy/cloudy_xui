// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Apple's menu closing while the app keeps it open. Native replies as the
// close starts; an app that answers a clean close by opening again in that
// frame (or by keeping `open` true and rebuilding, which reads the same)
// rebuilds with `open` still true, so the menu presents again rather than
// read open with nothing shown. Only then: a close the app ignores, a menu
// with no row and a present that failed never present again on a later
// rebuild.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// How the app answers the menu asking to close.
enum _Answer {
  /// Takes the close, then opens again in the same frame, once.
  reopen,

  /// Keeps `open` true, rebuilding.
  refuse,

  /// Does nothing.
  ignore,

  /// Takes the close 50 ms later, as an app awaiting a save does.
  later,
}

/// The app.
class _App extends StatefulWidget {
  /// Constructs the app.
  // ignore: unnecessary_type_name_in_constructor
  const _App({required this.log, required this.answer, this.rows = true});

  final List<String> log;
  final _Answer answer;
  final bool rows;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  bool open = false;
  bool reopened = false;

  void show() => setState(() => open = true);

  void poke() => setState(() {});

  void _open(bool value) {
    widget.log.add('open:$value');
    switch (widget.answer) {
      case _Answer.reopen:
        setState(() => open = value);
        if (!value && !reopened) {
          reopened = true;
          widget.log.add('open:true');
          setState(() => open = true);
        }
      case _Answer.refuse:
        setState(() => open = true);
      case _Answer.ignore:
        break;
      case _Answer.later:
        unawaited(
          Future<void>.delayed(
            const Duration(milliseconds: 50),
            () => setState(() => open = value),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: CloudyMenu(
      open: open,
      onOpenChanged: _open,
      anchor: CloudyButton(label: 'Actions', onPressed: () {}),
      items: [
        if (widget.rows) CloudyMenuItem(label: 'Rename', onPressed: () {}),
      ],
    ),
  );
}

Future<GlassNative> _mount(WidgetTester tester, _App app) async {
  final native = GlassNative(tester)
    ..support = {'available': true, 'reduceTransparency': false}
    ..install();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(body: app),
    ),
  );
  await tester.pumpAndSettle();
  return native;
}

_AppState _app(WidgetTester tester) =>
    tester.state<_AppState>(find.byType(_App));

int _presents(GlassNative native) =>
    native.supportCalls.where((c) => c.method == 'presentMenu').length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('an open in the frame of the close presents again', (
    tester,
  ) async {
    final log = <String>[];
    final native = await _mount(tester, _App(log: log, answer: _Answer.reopen));
    final first = native.menuReply = Completer<Object?>();
    _app(tester).show();
    await tester.pumpAndSettle();
    expect(_presents(native), 1);
    native.menuReply = Completer<Object?>();
    first.complete();
    await tester.pumpAndSettle();
    expect(log, ['open:false', 'open:true']);
    expect(_presents(native), 2);
  }, variant: _iOS);

  testWidgets('a close the app ignores, then an unrelated rebuild, presents '
      'nothing', (tester) async {
    final log = <String>[];
    final native = await _mount(tester, _App(log: log, answer: _Answer.ignore));
    final first = native.menuReply = Completer<Object?>();
    _app(tester).show();
    await tester.pumpAndSettle();
    native.menuReply = Completer<Object?>();
    first.complete();
    await tester.pumpAndSettle();
    expect(log, ['open:false']);
    _app(tester).poke();
    await tester.pumpAndSettle();
    expect(_presents(native), 1);
  }, variant: _iOS);

  testWidgets('a menu with no row asks to close once, however the app '
      'answers', (tester) async {
    final log = <String>[];
    await _mount(tester, _App(log: log, answer: _Answer.refuse, rows: false));
    _app(tester).show();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(log, ['open:false']);
    expect(tester.binding.hasScheduledFrame, isFalse);
  }, variant: _iOS);

  testWidgets('a present that failed is not sent again on later frames', (
    tester,
  ) async {
    final log = <String>[];
    final native = await _mount(tester, _App(log: log, answer: _Answer.refuse));
    final failing = native.menuReply = Completer<Object?>();
    // Every present reads this one failure; nothing awaits it before then.
    failing.future.ignore();
    failing.completeError(PlatformException(code: 'no-view', message: 'none'));
    _app(tester).show();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    var reports = 0;
    while (tester.takeException() != null) {
      reports++;
    }
    expect(reports, 1);
    expect(_presents(native), 1);
    expect(log, ['open:false']);
  }, variant: _iOS);

  testWidgets('a present UIKit declines closes quietly and never presents '
      'again, the app refusing or not', (tester) async {
    final log = <String>[];
    final native = await _mount(tester, _App(log: log, answer: _Answer.refuse));
    final declined = native.menuReply = Completer<Object?>();
    declined.future.ignore();
    declined.completeError(
      PlatformException(code: 'declined', message: 'UIKit showed no menu'),
    );
    _app(tester).show();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
    expect(_presents(native), 1);
    expect(log, ['open:false']);
    expect(tester.binding.hasScheduledFrame, isFalse);
  }, variant: _iOS);

  testWidgets('an app taking the close after an await, with an unrelated '
      'rebuild in the close frame, gets no present back', (tester) async {
    final log = <String>[];
    final native = await _mount(tester, _App(log: log, answer: _Answer.later));
    final first = native.menuReply = Completer<Object?>();
    _app(tester).show();
    await tester.pumpAndSettle();
    native.menuReply = Completer<Object?>();
    first.complete();
    // The reply lands and asks the app to close, before any frame.
    for (var i = 0; i < 50; i++) {
      await Future<void>.microtask(() {});
    }
    expect(log, ['open:false']);
    _app(tester).poke();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(_presents(native), 1);
    expect(
      native.supportCalls.where((c) => c.method == 'dismissMenu'),
      isEmpty,
    );
    expect(_app(tester).open, isFalse);
  }, variant: _iOS);
}
