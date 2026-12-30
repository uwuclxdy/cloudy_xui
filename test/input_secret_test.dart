// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput's secret field: one line of dots with an eye that shows the
// words and hides them again; nothing suggested, learned, copied or restored
// while hidden; hidden again off the app and off its page.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyAnchoredMenu;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

Widget _app(
  Widget child, {
  String? restorationId,
  GlobalKey<NavigatorState>? key,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  restorationScopeId: restorationId,
  navigatorKey: key,
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

CloudyInput _secret({
  TextEditingController? controller,
  FocusNode? focusNode,
  String? label = 'Password',
  String? error,
  String? semanticLabel,
  ValueChanged<String>? onChanged,
  Widget? trailing,
  Iterable<String>? autofillHints,
  bool enabled = true,
}) => CloudyInput(
  controller: controller,
  focusNode: focusNode,
  label: label,
  error: error,
  semanticLabel: semanticLabel,
  secret: true,
  enabled: enabled,
  onChanged: onChanged,
  trailing: trailing,
  autofillHints: autofillHints,
);

EditableText _editable(WidgetTester tester, {bool skipOffstage = true}) =>
    tester.widget<EditableText>(
      find.byType(EditableText, skipOffstage: skipOffstage),
    );

void main() {
  testWidgets('hidden: one line of dots, no suggestions or learning, a '
      'password autofill, the eye after the app control', (tester) async {
    final handle = tester.ensureSemantics();
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(
        _secret(
          controller: words,
          focusNode: focus,
          trailing: CloudyPressable(
            onPressed: () {},
            semanticLabel: 'Clear',
            child: const SizedBox.square(dimension: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = _editable(tester);
    expect(field.obscureText, isTrue);
    expect(field.maxLines, 1);
    expect(field.enableSuggestions, isFalse);
    expect(field.autocorrect, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
    expect(field.keyboardType, TextInputType.visiblePassword);
    expect(field.autofillHints, [AutofillHints.password]);
    expect(
      tester.getRect(find.bySemanticsLabel('Clear')).right,
      lessThanOrEqualTo(
        tester.getRect(find.bySemanticsLabel('Show password')).left,
      ),
    );
    final data = tester
        .getSemantics(find.byType(EditableText))
        .getSemanticsData();
    expect(data.value, '\u2022' * 7);
    expect(data.label.contains('hunter2'), isFalse);
    expect(data.flagsCollection.isObscured, isTrue);
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    expect(state.copyEnabled, isFalse);
    expect(state.cutEnabled, isFalse);
    final labels = state.contextMenuButtonItems.map((item) => item.label);
    expect(labels, isNot(contains('Copy')));
    expect(labels, isNot(contains('Cut')));
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add(
            (call.arguments as Map<Object?, Object?>)['text']! as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    words.selection = const TextSelection(baseOffset: 0, extentOffset: 7);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(copied, isEmpty);
    expect(words.text, 'hunter2');
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    expect(find.bySemanticsLabel('Hide password'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(EditableText)).getSemanticsData().value,
      'hunter2',
    );
    await tester.tap(find.bySemanticsLabel('Hide password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('shown, the words copy; the app autofill hints stay', (
    tester,
  ) async {
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(
      _app(
        _secret(
          controller: words,
          autofillHints: const [AutofillHints.newPassword],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_editable(tester).autofillHints, [AutofillHints.newPassword]);
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add(
            (call.arguments as Map<Object?, Object?>)['text']! as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    words.selection = const TextSelection(baseOffset: 0, extentOffset: 6);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(copied, ['hunter']);
  });

  testWidgets('the eye keeps the caret on its letter and the focus', (
    tester,
  ) async {
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(_app(_secret(controller: words, focusNode: focus)));
    await tester.showKeyboard(find.byType(EditableText));
    words.selection = const TextSelection.collapsed(offset: 4);
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pump(const Duration(milliseconds: 48));
    expect(words.selection, const TextSelection.collapsed(offset: 4));
    expect(focus.hasFocus, isTrue);
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    await tester.tap(find.bySemanticsLabel('Hide password'));
    await tester.pump(const Duration(milliseconds: 48));
    expect(words.selection, const TextSelection.collapsed(offset: 4));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
  });

  testWidgets('it hides again when the app goes away and when its page is '
      'covered', (tester) async {
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(_secret(controller: words), key: navigator));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Next')),
      ),
    );
    await tester.pumpAndSettle();
    expect(_editable(tester, skipOffstage: false).obscureText, isTrue);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
  });

  // What opens over the page, and what only comes with typing in it.
  for (final (name, apple, hides, open)
      in <(String, bool, bool, Future<void> Function(WidgetTester))>[
        (
          'a dialog over a page in a navigator of its own',
          false,
          true,
          (tester) async {
            showDialog<void>(
              context: tester.element(find.byType(CloudyInput)),
              builder: (_) => const Text('Sure?'),
            );
          },
        ),
        (
          'a drawn menu',
          false,
          true,
          (tester) => tester.tap(find.text('Sort')),
        ),
        ("Apple's menu", true, true, (tester) => tester.tap(find.text('Sort'))),
        (
          "Apple's alert",
          true,
          true,
          (tester) async => unawaited(
            showCloudyAlert<bool>(
              context: tester.element(find.byType(CloudyInput)),
              title: 'Sure?',
              actions: const [
                CloudyAlertAction(
                  label: 'No',
                  value: false,
                  role: CloudyAlertRole.cancel,
                ),
              ],
            ),
          ),
        ),
        (
          'the keyboard',
          false,
          false,
          (tester) => tester.showKeyboard(find.byType(EditableText)),
        ),
        (
          'the bar of a selection',
          false,
          false,
          (tester) => tester.longPress(find.byType(EditableText)),
        ),
      ]) {
    testWidgets(
      '$name ${hides ? 'hides' : 'keeps'} a shown secret',
      (tester) async {
        if (apple) {
          GlassNative(tester)
            ..menuReply = Completer<Object?>()
            ..alertReply = Completer<Object?>()
            ..install();
          addTearDown(CloudyGlassSupport.debugReset);
        }
        final words = TextEditingController(text: 'hunter2');
        addTearDown(words.dispose);
        final sorts = ValueNotifier(false);
        addTearDown(sorts.dispose);
        await tester.pumpWidget(
          _app(
            Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => Column(
                  children: [
                    _secret(controller: words),
                    ValueListenableBuilder(
                      valueListenable: sorts,
                      builder: (_, open, _) => CloudyAnchoredMenu(
                        open: open,
                        onOpenChanged: (open) => sorts.value = open,
                        items: const [CloudyMenuItem(label: 'By name')],
                        anchor: TextButton(
                          onPressed: () => sorts.value = true,
                          child: const Text('Sort'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Show password'));
        await tester.pumpAndSettle();
        expect(_editable(tester).obscureText, isFalse);
        await open(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(_editable(tester).obscureText, hides);
      },
      variant: TargetPlatformVariant.only(
        apple ? TargetPlatform.iOS : TargetPlatform.android,
      ),
    );
  }

  testWidgets('two hidden passwords as long as each other look the same, '
      'typed in, cut and hidden on the way', (tester) async {
    tester.platformDispatcher.brieflyShowPasswordTestValue = false;
    addTearDown(tester.platformDispatcher.resetBrieflyShowPassword);
    Future<List<Uint8List>> pictures(String text) async {
      final key = GlobalKey();
      final words = TextEditingController(text: text);
      addTearDown(words.dispose);
      final all = <Uint8List>[];
      Future<void> look() async {
        final box = key.currentContext!.findRenderObject()!;
        await tester.runAsync(() async {
          final image = await (box as RenderRepaintBoundary).toImage();
          all.add((await image.toByteData())!.buffer.asUint8List());
          image.dispose();
        });
      }

      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _app(_secret(controller: words)),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      await look();
      for (final shown in [true, false]) {
        await tester.tap(
          find.bySemanticsLabel('${shown ? 'Show' : 'Hide'} password'),
        );
        await tester.pump();
        await tester.pump(Duration(milliseconds: shown ? 400 : 48));
      }
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await look();
      await tester.pumpAndSettle();
      for (final (typed, caret) in [
        ('${text.substring(0, 4)}a${text.substring(4)}', 5),
        (text, 4),
      ]) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: typed,
            selection: TextSelection.collapsed(offset: caret),
          ),
        );
        await tester.pump();
        await look();
        await tester.pump(const Duration(milliseconds: 48));
        await look();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
      return all;
    }

    final (one, other) = (
      await pictures('iaaaaaai'),
      await pictures('WbmaM.QW'),
    );
    expect(one, hasLength(6));
    for (final (i, picture) in one.indexed) {
      expect(listEquals(picture, other[i]), isTrue, reason: 'picture $i');
    }
  });

  testWidgets('a disabled secret takes no eye press and keeps no eye press '
      'to give', (tester) async {
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(_app(_secret(controller: words, enabled: false)));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('a new controller hides the words again', (tester) async {
    final first = TextEditingController(text: 'hunter2');
    final second = TextEditingController(text: 'another');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(_app(_secret(controller: first)));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    await tester.pumpWidget(_app(_secret(controller: second)));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
  });

  testWidgets('nothing of a secret is in the restoration data', (tester) async {
    final words = TextEditingController();
    addTearDown(words.dispose);
    await tester.pumpWidget(
      _app(_secret(controller: words), restorationId: 'app'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'hunter2');
    await tester.pumpAndSettle();
    final data = await tester.getRestorationData();
    // The test reads the framework's serialized restoration data.
    // ignore: invalid_use_of_protected_member
    final raw = data.binary ?? const <int>[];
    expect(String.fromCharCodes(raw), isNot(contains('hunter2')));
    expect(words.text, 'hunter2');
  });

  testWidgets('mixes with maxLines, the composer ways or a code are refused '
      'once', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    for (final (name, input) in <(String, CloudyInput)>[
      (
        'maxLines',
        const CloudyInput(secret: true, semanticLabel: 'Password', maxLines: 2),
      ),
      (
        'multiline',
        const CloudyInput(
          secret: true,
          semanticLabel: 'Password',
          variant: CloudyInputVariant.multiline,
        ),
      ),
      (
        'submitOn',
        const CloudyInput(
          secret: true,
          semanticLabel: 'Password',
          submitOn: CloudySubmitOn.modifierEnter,
        ),
      ),
      (
        'oneTimeCode',
        const CloudyInput(
          secret: true,
          semanticLabel: 'Password',
          autofillHints: [AutofillHints.oneTimeCode],
        ),
      ),
    ]) {
      errors.clear();
      await tester.pumpWidget(
        _app(KeyedSubtree(key: UniqueKey(), child: input)),
      );
      await tester.pump();
      expect(errors, hasLength(1), reason: name);
      expect(errors.single.exception.toString(), contains(name), reason: name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a labelled secret field names itself once and reads dots', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(
      _app(_secret(controller: words, error: 'Too short.', onChanged: (_) {})),
    );
    await tester.pumpAndSettle();
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Too short.'), findsOneWidget);
    final data = tester
        .getSemantics(find.byType(EditableText))
        .getSemanticsData();
    expect(data.label, contains('Password'));
    expect('Password'.allMatches(data.label).length, 1);
    expect(data.value, '\u2022' * 7);
    expect(data.validationResult, SemanticsValidationResult.invalid);
    handle.dispose();
  });

  testWidgets('a secret field fits large text and right-to-left, and its eye '
      'stays inside it', (tester) async {
    for (final (direction, width, scale) in [
      (TextDirection.ltr, 360.0, 1.3),
      (TextDirection.ltr, 393.0, 2.0),
      (TextDirection.rtl, 393.0, 2.0),
    ]) {
      final words = TextEditingController(text: 'hunter2');
      addTearDown(words.dispose);
      tester.view
        ..physicalSize = Size(width, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: direction, child: child!),
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: _secret(
                controller: words,
                error: 'Use at least 8 characters.',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byKey(const ValueKey('cloudyInputBox')));
      final eye = tester.getRect(find.bySemanticsLabel('Show password'));
      expect(box.contains(eye.center), isTrue, reason: '$direction $scale');
      await tester.tap(find.bySemanticsLabel('Show password'));
      await tester.pumpAndSettle();
      expect(_editable(tester).obscureText, isFalse);
      expect(find.bySemanticsLabel('Hide password'), findsOneWidget);
    }
  });

  testWidgets('a shown secret hides again when its tab page goes out of '
      'sight', (tester) async {
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    final tab = ValueNotifier(0);
    addTearDown(tab.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: tab,
            builder: (context, at, _) => CloudyTabPages(
              selectedIndex: at,
              children: [
                CloudyInput(controller: words, secret: true, label: 'Password'),
                const Center(child: Text('Another page')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    tab.value = 1;
    await tester.pumpAndSettle();
    expect(_editable(tester, skipOffstage: false).obscureText, isTrue);
    tab.value = 0;
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
  });

  testWidgets('under reduced motion a password whose first letter was just '
      'typed is never empty as it shows', (tester) async {
    tester.platformDispatcher.brieflyShowPasswordTestValue = true;
    addTearDown(tester.platformDispatcher.resetBrieflyShowPassword);
    final key = GlobalKey();
    final words = TextEditingController(text: 'unter2');
    addTearDown(words.dispose);
    final rebuild = ValueNotifier(0);
    addTearDown(rebuild.dispose);
    Future<Uint8List> look() async {
      final box = key.currentContext!.findRenderObject()!;
      late Uint8List bytes;
      await tester.runAsync(() async {
        final image = await (box as RenderRepaintBoundary).toImage();
        bytes = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
      });
      return bytes;
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: ValueListenableBuilder(
                  valueListenable: rebuild,
                  builder: (context, _, _) => _secret(controller: words),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    words.value = const TextEditingValue(
      text: 'unter2',
      selection: TextSelection.collapsed(offset: 0),
    );
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hunter2',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    rebuild.value++;
    await tester.pump();
    final rect = tester.getRect(find.byType(EditableText));
    final width =
        (tester.view.physicalSize.width / tester.view.devicePixelRatio).round();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pump();
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final frame = await look();
      int at(int x, int y) => (y * width + x) * 4;
      final ground = frame.sublist(
        at(rect.right.round() - 4, rect.top.round() + 4),
        at(rect.right.round() - 4, rect.top.round() + 4) + 4,
      );
      var ink = 0;
      for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
        for (var x = rect.left.round() + 40; x < rect.right.round() - 4; x++) {
          final k = at(x, y);
          if (frame[k] != ground[0] ||
              frame[k + 1] != ground[1] ||
              frame[k + 2] != ground[2]) {
            ink++;
          }
        }
      }
      expect(ink, greaterThan(0), reason: 'frame $i');
    }
  });

  testWidgets('a shown password keeps smart punctuation, suggestions and '
      'autocorrect off for the keyboard', (tester) async {
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(_app(_secret(controller: words)));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText));
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    final config = tester.testTextInput.setClientArgs!;
    expect(config['obscureText'], isFalse);
    expect(config['smartDashesType'], '${SmartDashesType.disabled.index}');
    expect(config['smartQuotesType'], '${SmartQuotesType.disabled.index}');
    expect(config['autocorrect'], isFalse);
    expect(config['enableSuggestions'], isFalse);
    expect(config['enableIMEPersonalizedLearning'], isFalse);
  });

  testWidgets('a selection bar left open over a shown password is gone when '
      'the app returns and the field has hidden', (tester) async {
    final sent = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.processText,
      (call) async {
        sent.add('${call.method} ${call.arguments}');
        return call.method == 'ProcessText.queryTextActions'
            ? <String, String>{'x': 'Translate'}
            : null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData' ||
            call.method.startsWith('Share')) {
          sent.add('${call.method} ${call.arguments}');
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.processText,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(_app(_secret(controller: words)));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText));
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    await tester.longPressAt(
      tester.getTopLeft(find.byType(EditableText)) + const Offset(20, 10),
    );
    await tester.pumpAndSettle();
    expect(find.text('Translate'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 100));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(find.text('Translate'), findsNothing);
    expect(find.text('Share'), findsNothing);
    for (final label in ['Copy', 'Translate', 'Share']) {
      final item = find.text(label);
      if (item.evaluate().isEmpty) continue;
      await tester.tap(item);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(sent.where((line) => line.contains('hunter2')), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a field whose secret is turned on or off while written in '
      'keeps its keyboard, words and caret', (tester) async {
    final secret = ValueNotifier(false);
    addTearDown(secret.dispose);
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: secret,
          builder: (context, on, _) => CloudyInput(
            controller: words,
            focusNode: focus,
            label: 'Password',
            secret: on,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText));
    words.selection = const TextSelection.collapsed(offset: 6);
    await tester.pump();
    final first = tester.state<EditableTextState>(find.byType(EditableText));
    for (final (on, typed) in [(true, 'hunter2!'), (false, 'hunter2!?')]) {
      secret.value = on;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'secret $on');
      expect(
        identical(
          tester.state<EditableTextState>(find.byType(EditableText)),
          first,
        ),
        isTrue,
        reason: 'secret $on',
      );
      expect(focus.hasFocus, isTrue, reason: 'secret $on');
      expect(tester.testTextInput.isVisible, isTrue, reason: 'secret $on');
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: typed,
          selection: TextSelection.collapsed(offset: typed.length),
        ),
      );
      await tester.pump();
      expect(words.text, typed, reason: 'secret $on');
      expect(
        words.selection,
        TextSelection.collapsed(offset: typed.length),
        reason: 'secret $on',
      );
    }
  });

  testWidgets('a field made secret later hides again when its tab page goes '
      'out of sight', (tester) async {
    final secret = ValueNotifier(false);
    addTearDown(secret.dispose);
    final tab = ValueNotifier(0);
    addTearDown(tab.dispose);
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: Listenable.merge([secret, tab]),
            builder: (context, _) => CloudyTabPages(
              selectedIndex: tab.value,
              children: [
                CloudyInput(
                  controller: words,
                  label: 'Password',
                  secret: secret.value,
                ),
                const Center(child: Text('Another page')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    secret.value = true;
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    tab.value = 1;
    await tester.pumpAndSettle();
    expect(_editable(tester, skipOffstage: false).obscureText, isTrue);
    tab.value = 0;
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
  });

  testWidgets('a shown password hides and its eye is off when the field is '
      'turned off', (tester) async {
    final handle = tester.ensureSemantics();
    final on = ValueNotifier(true);
    addTearDown(on.dispose);
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: on,
          builder: (context, enabled, _) =>
              _secret(controller: words, enabled: enabled),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isFalse);
    on.value = false;
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    expect(find.bySemanticsLabel('Hide password'), findsNothing);
    final eye = tester
        .getSemantics(find.bySemanticsLabel('Show password'))
        .getSemanticsData();
    expect(eye.hasAction(SemanticsAction.tap), isFalse);
    await tester.tap(
      find.bySemanticsLabel('Show password'),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(_editable(tester).obscureText, isTrue);
    handle.dispose();
  });

  testWidgets('a long password hidden by the app going away, a dialog or '
      'another tab looks the same whatever its letters', (tester) async {
    tester.platformDispatcher.brieflyShowPasswordTestValue = false;
    addTearDown(tester.platformDispatcher.resetBrieflyShowPassword);
    tester.view
      ..physicalSize = const Size(393, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    Future<(Uint8List, double)> snap(String text, String way) async {
      final words = TextEditingController(text: text);
      final tab = ValueNotifier(0);
      final navigator = GlobalKey<NavigatorState>();
      Widget body() => Padding(
        padding: const EdgeInsets.all(16),
        child: CloudyInput(controller: words, label: 'P', secret: true),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            navigatorKey: navigator,
            theme: buildCloudyTheme(),
            home: Scaffold(
              body: way == 'another tab'
                  ? ValueListenableBuilder<int>(
                      valueListenable: tab,
                      builder: (context, at, _) => CloudyTabPages(
                        selectedIndex: at,
                        children: [
                          body(),
                          const Center(child: Text('Other')),
                        ],
                      ),
                    )
                  : body(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byType(EditableText).first);
      words.selection = TextSelection.collapsed(offset: words.text.length);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Show password'));
      await tester.pumpAndSettle();
      expect(_editable(tester).obscureText, isFalse);
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .bringIntoView(TextPosition(offset: words.text.length));
      await tester.pumpAndSettle();
      switch (way) {
        case 'the app going away':
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          await tester.pump();
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
        case 'a dialog':
          showDialog<void>(
            context: tester.element(find.byType(CloudyInput)),
            builder: (_) => const Text('Sure?'),
          );
          await tester.pumpAndSettle();
          navigator.currentState!.pop();
        case 'another tab':
          tab.value = 1;
          await tester.pumpAndSettle();
          tab.value = 0;
      }
      await tester.pumpAndSettle();
      expect(_editable(tester).obscureText, isTrue, reason: '$way $text');
      final scroll = tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .scrollController!
          .position
          .pixels;
      late Uint8List bytes;
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        bytes = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      words.dispose();
      tab.dispose();
      return (bytes, scroll);
    }

    for (final way in ['the app going away', 'a dialog', 'another tab']) {
      final shots = [
        for (final sign in ['i', 'e', 'W']) await snap(sign * 40, way),
      ];
      for (final shot in shots.skip(1)) {
        expect(shot.$2, shots.first.$2, reason: '$way scroll');
        expect(
          listEquals(shot.$1, shots.first.$1),
          isTrue,
          reason: '$way picture',
        );
      }
    }
  });
}
