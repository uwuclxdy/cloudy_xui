// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect: a pick Dart refuses sends Apple's button back to the app's
// value; the native select keeps its one platform view while the window crosses
// the 768 rule; a failed primary action is reported once, naming it.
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
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(body: Center(child: child)),
);

int _creates(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('a pick of a row disabled since the menu opened is refused and '
      "Apple's button is sent back to the app's value", (tester) async {
    final native = GlassNative(tester)..install();
    final heard = <_Env>[];
    final staged = [
      for (final o in _options)
        CloudySelectOption(
          value: o.value,
          label: o.label,
          enabled: o.value != _Env.staging && o.enabled,
        ),
    ];
    Widget select(List<CloudySelectOption<_Env>> options) => CloudySelect<_Env>(
      value: _Env.production,
      options: options,
      onChanged: heard.add,
      semanticLabel: 'Environment',
    );
    await tester.pumpWidget(_app(select(_options)));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(select(staged)));
    await tester.pumpAndSettle();
    final before = native.barUpdates[_control]!.length;
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    await native.barEvent(_control, 'changed', {'value': 1});
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(heard, isEmpty);
    expect(errors, hasLength(1));
    expect(native.barUpdates[_control]!.length, greaterThan(before));
    expect(native.bar(_control)['value'], 0);
  }, variant: _iOS);

  testWidgets('the native select in a setting row keeps its one view and its '
      'focus as the window crosses 768', (tester) async {
    final native = GlassNative(tester)..install();
    final node = FocusNode();
    addTearDown(node.dispose);
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(874, 402);
    await tester.pumpWidget(
      _app(
        CloudyBlock(
          children: [
            CloudySettingRow(
              label: 'Environment',
              control: CloudySelect<_Env>(
                value: _Env.production,
                options: _options,
                focusNode: node,
                onChanged: (_) {},
                semanticLabel: 'Environment',
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    node.requestFocus();
    await tester.pumpAndSettle();
    final before = _creates(native);
    expect(node.hasPrimaryFocus, isTrue);
    tester.view.physicalSize = const Size(402, 874);
    await tester.pumpAndSettle();
    expect(_creates(native), before);
    expect(node.hasPrimaryFocus, isTrue);
  }, variant: _iOS);

  testWidgets('a failed primary action is reported once, naming it', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(
        CloudySelect<_Env>(
          value: _Env.production,
          options: _options,
          focusNode: node,
          autofocus: true,
          onChanged: (_) {},
          semanticLabel: 'Environment',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final id =
        (native.viewCalls
                    .lastWhere(
                      (c) =>
                          c.method == 'create' &&
                          (c.arguments as Map<Object?, Object?>)['viewType'] ==
                              _control,
                    )
                    .arguments
                as Map<Object?, Object?>)['id']!
            as int;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel('$_control/$id'),
      (call) async => throw PlatformException(code: 'unsupported'),
    );
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    expect(errors, hasLength(1));
    expect(
      errors.single.context.toString(),
      "while running the native select's primary action",
    );
  }, variant: _iOS);
}
