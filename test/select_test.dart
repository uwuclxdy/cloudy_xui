// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect: one whole select taking typed options. On iOS with Liquid Glass
// it is Apple's menu button, a `select` kind in a `cloudy_xui/control` platform
// view fed the options as data; everywhere else it is the package's trigger
// that grows into the options. The value is one of the options, or null while
// none is picked; `onChanged: null` disables it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

enum _Env { production, staging, development, local }

const List<CloudySelectOption<_Env>> _options = [
  CloudySelectOption(value: _Env.production, label: 'Production'),
  CloudySelectOption(value: _Env.staging, label: 'Staging'),
  CloudySelectOption(
    value: _Env.development,
    label: 'Development',
    enabled: false,
  ),
  CloudySelectOption(value: _Env.local, label: 'Local'),
];

const _control = 'cloudy_xui/control';
const _panel = ValueKey<String>('cloudySelectMenu');

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
const _drawn = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.macOS,
});

Widget _select({
  required ValueChanged<_Env>? onChanged,
  _Env? value = _Env.production,
  String placeholder = 'Choose',
  List<CloudySelectOption<_Env>> options = _options,
  bool invalid = false,
  FocusNode? focusNode,
  bool autofocus = false,
  Brightness brightness = Brightness.dark,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Scaffold(
    body: Center(
      child: CloudySelect<_Env>(
        value: value,
        placeholder: placeholder,
        options: options,
        onChanged: onChanged,
        error: invalid ? 'Pick another.' : null,
        focusNode: focusNode,
        autofocus: autofocus,
        semanticLabel: 'Environment',
      ),
    ),
  ),
);

Finder _row(String label) =>
    find.descendant(of: find.byKey(_panel), matching: find.text(label));

/// Every `cloudy_xui/control` view Dart asked the platform to create.
int _created(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('drawn', () {
    testWidgets(
      'the trigger shows the picked label and no panel until opened',
      (tester) async {
        await tester.pumpWidget(_select(onChanged: (_) {}));
        await tester.pumpAndSettle();
        expect(find.text('Production'), findsOneWidget);
        expect(find.text('Staging'), findsNothing);
        expect(find.byKey(_panel), findsNothing);
        expect(find.byType(UiKitView), findsNothing);
      },
      variant: _drawn,
    );

    testWidgets('a tap opens every option, the picked one selected', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_select(onChanged: (_) {}));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Production'));
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsOneWidget);
      for (final option in _options) {
        expect(_row(option.label), findsOneWidget);
      }
      expect(
        tester.getSemantics(_row('Production')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(_row('Staging')),
        isSemantics(isSelected: false),
      );
      semantics.dispose();
    }, variant: _drawn);

    testWidgets('a tap on an option hears its value once and closes', (
      tester,
    ) async {
      final heard = <_Env>[];
      await tester.pumpWidget(_select(onChanged: heard.add));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Production'));
      await tester.pumpAndSettle();
      await tester.tap(_row('Staging'));
      await tester.pumpAndSettle();
      expect(heard, [_Env.staging]);
      expect(find.byKey(_panel), findsNothing);
    }, variant: _drawn);

    testWidgets('a disabled option takes no pick', (tester) async {
      final heard = <_Env>[];
      await tester.pumpWidget(_select(onChanged: heard.add));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Production'));
      await tester.pumpAndSettle();
      await tester.tap(_row('Development'));
      await tester.pumpAndSettle();
      expect(heard, isEmpty);
    }, variant: _drawn);

    testWidgets('onChanged null disables the select', (tester) async {
      await tester.pumpWidget(_select(onChanged: null));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Production'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsNothing);
    }, variant: _drawn);

    testWidgets(
      'ArrowDown opens on the picked row, arrows skip a disabled row, Enter '
      'picks and focus stays on the trigger',
      (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final heard = <_Env>[];
        await tester.pumpWidget(
          _select(onChanged: heard.add, focusNode: focus, autofocus: true),
        );
        await tester.pumpAndSettle();
        await _key(tester, LogicalKeyboardKey.arrowDown);
        expect(find.byKey(_panel), findsOneWidget);
        expect(heard, isEmpty);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.enter);
        expect(heard, [_Env.local]);
        expect(find.byKey(_panel), findsNothing);
        expect(focus.hasPrimaryFocus, isTrue);
      },
      variant: _drawn,
    );

    testWidgets('arrows wrap, Home and End jump', (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final heard = <_Env>[];
      await tester.pumpWidget(
        _select(onChanged: heard.add, focusNode: focus, autofocus: true),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(heard, [_Env.local]);
      await _key(tester, LogicalKeyboardKey.space);
      await _key(tester, LogicalKeyboardKey.end);
      await _key(tester, LogicalKeyboardKey.home);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.space);
      expect(heard, [_Env.local, _Env.staging]);
    }, variant: _drawn);

    testWidgets('a select removed in the frame an arrow moved it names no '
        'row', (tester) async {
      final announced = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            message,
          ) async {
            final map = message as Map<Object?, Object?>;
            if (map['type'] == 'announce') {
              announced.add(
                (map['data']! as Map<Object?, Object?>)['message']! as String,
              );
            }
            return null;
          });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            ),
      );
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _select(onChanged: (_) {}, focusNode: focus, autofocus: true),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.enter);
      // The open names the picked row, so the channel is heard.
      expect(announced, ['Production']);
      final heard = announced.length;
      // The arrow schedules its announcement; the removal lands in the same
      // frame.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(announced.skip(heard), isEmpty);
    }, variant: _drawn);

    testWidgets('Escape closes with no pick and focus stays on the trigger', (
      tester,
    ) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final heard = <_Env>[];
      await tester.pumpWidget(
        _select(onChanged: heard.add, focusNode: focus, autofocus: true),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.space);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(heard, isEmpty);
      expect(find.byKey(_panel), findsNothing);
      expect(focus.hasPrimaryFocus, isTrue);
    }, variant: _drawn);

    testWidgets('the select is as wide as its longest option, whatever is '
        'picked', (tester) async {
      await tester.pumpWidget(_select(onChanged: (_) {}));
      await tester.pumpAndSettle();
      final long = tester.getSize(find.byType(CloudySelect<_Env>)).width;
      await tester.pumpWidget(_select(onChanged: (_) {}, value: _Env.local));
      await tester.pumpAndSettle();
      final short = tester.getSize(find.byType(CloudySelect<_Env>)).width;
      expect(short, long);
      expect(long, lessThan(800));
    }, variant: _drawn);

    testWidgets('with none picked it says so and reads it to a screen reader, '
        'takes the first pick, and keeps its width', (tester) async {
      final semantics = tester.ensureSemantics();
      final value = ValueNotifier<_Env?>(null);
      addTearDown(value.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: value,
          builder: (context, env, _) => _select(
            value: env,
            placeholder: 'Choose an environment',
            onChanged: (next) => value.value = next,
          ),
        ),
      );
      final select = find.byType(CloudySelect<_Env>);
      final wide = tester.getSize(select).width;
      expect(
        tester.getSemantics(find.text('Choose an environment')),
        isSemantics(label: 'Environment', value: 'Choose an environment'),
      );
      await tester.tap(select);
      await tester.pumpAndSettle();
      await tester.tap(_row('Staging'));
      await tester.pumpAndSettle();
      expect(value.value, _Env.staging);
      expect(find.text('Staging'), findsOneWidget);
      expect(find.text('Choose an environment'), findsNothing);
      expect(tester.getSize(select).width, wide);
      semantics.dispose();
    }, variant: _drawn);

    testWidgets('a pick the app refuses closes it and leaves what was there', (
      tester,
    ) async {
      final heard = <_Env>[];
      await tester.pumpWidget(_select(onChanged: heard.add));
      await tester.tap(find.byType(CloudySelect<_Env>));
      await tester.pumpAndSettle();
      await tester.tap(_row('Local'));
      await tester.pumpAndSettle();
      expect(heard, [_Env.local]);
      expect(find.byKey(_panel), findsNothing);
      expect(find.text('Production'), findsOneWidget);
    }, variant: _drawn);

    // Where the row stands on a screen 600 high, and which way it opens.
    for (final (at, up) in [
      (Alignment.topCenter, false),
      (Alignment.bottomCenter, true),
    ]) {
      testWidgets('in a setting row at the $at the options come out of the row '
          'where there is room for them, and are picked there', (tester) async {
        _Env? heard;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Scaffold(
              body: Align(
                alignment: at,
                child: CloudySettingRow(
                  label: 'Environment',
                  control: CloudySelect<_Env>(
                    value: _Env.production,
                    options: _options,
                    onChanged: (value) => heard = value,
                    semanticLabel: 'Environment',
                  ),
                ),
              ),
            ),
          ),
        );
        final row = tester.getRect(find.byType(CloudySettingRow));
        await tester.tap(find.text('Production'));
        await tester.pumpAndSettle();
        final options = tester.getRect(find.byKey(_panel));
        expect((options.left, options.right), (row.left, row.right));
        expect(
          up ? options.bottom : options.top,
          up ? row.top : row.bottom,
          reason: 'the row stays free',
        );
        expect(options.top, greaterThanOrEqualTo(8));
        expect(options.bottom, lessThanOrEqualTo(600 - 8));
        await tester.tap(_row('Local'));
        await tester.pumpAndSettle();
        expect(heard, _Env.local);
        expect(find.byKey(_panel), findsNothing);
      });
    }

    testWidgets('the picked one of a long list comes to lie on the trigger, '
        'the first and the last as near to it as the screen lets them', (
      tester,
    ) async {
      for (final picked in [0, 20, 39]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Scaffold(
              key: ValueKey(picked),
              body: Center(
                child: CloudySelect<int>(
                  value: picked,
                  options: [
                    for (var i = 0; i < 40; i++)
                      CloudySelectOption(value: i, label: 'Voice $i'),
                  ],
                  onChanged: (_) {},
                  semanticLabel: 'Voice',
                ),
              ),
            ),
          ),
        );
        final trigger = tester.getCenter(find.byType(CloudySelect<int>)).dy;
        await tester.tap(find.byType(CloudySelect<int>));
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(_row('Voice $picked')).dy,
          picked == 20
              ? closeTo(trigger, 0.5)
              : inInclusiveRange(trigger - 200, trigger + 200),
          reason: '$picked',
        );
        expect(_row('Voice $picked').hitTestable(), findsOneWidget);
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
      }
    }, variant: _drawn);
  });

  group('native', () {
    testWidgets("iOS with Liquid Glass: Apple's menu button, fed the options, "
        "the field's name on the view's own node", (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_select(onChanged: (_) {}));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      final params = native.bar(_control);
      expect(params, containsPair('kind', 'select'));
      expect(
        params,
        containsPair('options', [
          'Production',
          'Staging',
          'Development',
          'Local',
        ]),
      );
      expect(params, containsPair('optionsEnabled', [true, true, false, true]));
      expect(params, containsPair('value', 0));
      expect(params, containsPair('enabled', true));
      expect(find.semantics.byLabel('Environment'), findsOne);
      expect(find.text('Production'), findsNothing);
      expect(find.byKey(_panel), findsNothing);
      semantics.dispose();
    }, variant: _iOS);

    testWidgets("with none picked Apple's button shows a row of its own that "
        'says so and takes no pick, and a pick hears the right value', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      final heard = <_Env>[];
      await tester.pumpWidget(
        _select(value: null, placeholder: 'None yet', onChanged: heard.add),
      );
      await tester.pumpAndSettle();
      final params = native.bar(_control);
      expect(params['options'], [
        'None yet',
        'Production',
        'Staging',
        'Development',
        'Local',
      ]);
      expect(params['optionsEnabled'], [false, true, true, false, true]);
      expect(params['value'], 0);
      await native.barEvent(_control, 'changed', {'value': 2});
      await tester.pump();
      expect(heard, [_Env.staging]);
    }, variant: _iOS);

    testWidgets(
      'the native select lays out at a real size on its first frame',
      (tester) async {
        GlassNative(tester).install();
        await tester.pumpWidget(_select(onChanged: (_) {}));
        await tester.pumpAndSettle();
        final size = tester.getSize(find.byType(UiKitView));
        expect(size.width, greaterThan(0));
        expect(size.height, greaterThan(0));
      },
      variant: _iOS,
    );

    testWidgets("a pick on Apple's menu hears its value once", (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <_Env>[];
      await tester.pumpWidget(_select(onChanged: heard.add));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'changed', {'value': 3});
      await tester.pump();
      expect(heard, [_Env.local]);
    }, variant: _iOS);

    testWidgets(
      'a pick naming a disabled or missing option is reported, never heard',
      (tester) async {
        final native = GlassNative(tester)..install();
        final heard = <_Env>[];
        await tester.pumpWidget(_select(onChanged: heard.add));
        await tester.pumpAndSettle();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        for (final bad in <Object>[2, 4, -1, '1', 1.0]) {
          await native.barEvent(_control, 'changed', {'value': bad});
        }
        await tester.pump();
        FlutterError.onError = previous;
        expect(heard, isEmpty);
        expect(reported, hasLength(5));
        expect(reported.first.library, 'cloudy_xui');
      },
      variant: _iOS,
    );

    // Apple's glass capsule is a glass surface: danger text re-floors there,
    // as the web's glass block does (dangerText measured 4.04:1 on the dark
    // capsule over a card, iOS 27.0 sim, 2026-10-18).
    testWidgets("invalid tints Apple's button the glass danger text", (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_select(onChanged: (_) {}));
      await tester.pumpAndSettle();
      final valid = native.bar(_control)['tint'];
      await tester.pumpWidget(_select(onChanged: (_) {}, invalid: true));
      await tester.pumpAndSettle();
      final invalid = native.bar(_control)['tint'];
      expect(invalid, isNot(valid));
      expect(invalid, cloudyMocha.glassDangerText.toARGB32());
      expect(_created(native), 1);
    }, variant: _iOS);

    testWidgets('onChanged null sends a disabled select', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_select(onChanged: null));
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('enabled', false));
    }, variant: _iOS);

    testWidgets(
      'a new value, new options and a theme switch reach the live view, never '
      'a new one',
      (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_select(onChanged: (_) {}));
        await tester.pumpAndSettle();
        await tester.pumpWidget(_select(onChanged: (_) {}, value: _Env.local));
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('value', 3));
        await tester.pumpWidget(
          _select(
            onChanged: (_) {},
            value: _Env.staging,
            options: const [
              CloudySelectOption(value: _Env.staging, label: 'Staging'),
              CloudySelectOption(value: _Env.local, label: 'Local'),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(
          native.bar(_control),
          containsPair('options', ['Staging', 'Local']),
        );
        expect(native.bar(_control), containsPair('value', 0));
        await tester.pumpWidget(
          _select(onChanged: (_) {}, brightness: Brightness.light),
        );
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('dark', false));
        expect(_created(native), 1);
      },
      variant: _iOS,
    );

    testWidgets('iOS without Liquid Glass keeps the drawn select', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(_select(onChanged: (_) {}));
      await tester.pumpAndSettle();
      expect(_created(native), 0);
      expect(find.text('Production'), findsOneWidget);
    }, variant: _iOS);

    testWidgets('Reduce Transparency on keeps the native select', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': true, 'reduceTransparency': true}
        ..install();
      await tester.pumpWidget(_select(onChanged: (_) {}));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
    }, variant: _iOS);
  });

  testWidgets('a list a finger has scrolled stays where it is as its select '
      'moves a little, and the option that is touched is the one picked', (
    tester,
  ) async {
    final above = ValueNotifier<double>(200);
    addTearDown(above.dispose);
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: above,
            builder: (context, height, _) => Column(
              children: [
                SizedBox(height: height),
                CloudySelect<int>(
                  semanticLabel: 'Row',
                  value: 1,
                  onChanged: (value) => picked = value,
                  options: [
                    for (var i = 0; i < 40; i++)
                      CloudySelectOption(value: i, label: 'Row $i'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Row 1'));
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byKey(_panel),
      matching: find.byType(Scrollable),
    );
    await tester.drag(list.first, const Offset(0, -300));
    await tester.pumpAndSettle();
    final aimed = tester.getCenter(_row('Row 9'));
    above.value = 199;
    await tester.pump();
    await tester.pump();
    await tester.tapAt(aimed);
    await tester.pumpAndSettle();
    expect(picked, 9);
  }, variant: _drawn);
}
