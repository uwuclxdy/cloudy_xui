// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Android back with a drawn panel open closes the panel first, as Android's
// own menus and dropdowns do; the page under it stays. The panels mount
// through an `OverlayPortal`, no route, so without a hook the navigator pops
// the page and the panel dies with it. Covers the back button
// (`handlePopRoute`) and a committed back gesture; a cancelled gesture leaves
// the panel open. Families: `CloudyMenu`, `CloudySelect`'s panel and
// `CloudyCommandPalette`.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _home = find.byKey(const ValueKey('home'));
final Finder _second = find.byKey(const ValueKey('second'));
final Finder _menuPanel = find.byKey(const ValueKey('cloudyMenuPanel'));
final Finder _selectPanel = find.byKey(const ValueKey('cloudySelectMenu'));
final Finder _palettePanel = find.byKey(const ValueKey('cloudyPalettePanel'));

/// The OS back gesture through Flutter's own channel, from the left edge.
Future<void> _gesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': <double>[4, 500],
          'progress': progress,
          'swipeEdge': 0,
        }
      : null;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

/// The back button.
Future<void> _button(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// A committed back gesture.
Future<void> _commit(WidgetTester tester) async {
  await _gesture(tester, 'startBackGesture', progress: 0.1);
  await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
  await _gesture(tester, 'commitBackGesture');
  await tester.pumpAndSettle();
}

/// An app on Android whose second page, pushed over home, holds [panel].
Widget _app(Widget panel) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: Builder(
    builder: (context) => Scaffold(
      key: const ValueKey('home'),
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                key: const ValueKey('second'),
                body: Center(child: panel),
              ),
            ),
          ),
          child: const Text('Open'),
        ),
      ),
    ),
  ),
);

Future<void> _openSecond(WidgetTester tester, Widget panel) async {
  await tester.pumpWidget(_app(panel));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  expect(_second, findsOneWidget);
}

/// A menu the app holds open, logging every ask.
class _Menu extends StatefulWidget {
  const new(this.log);
  final List<bool> log;
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => CloudyMenu(
    open: _open,
    onOpenChanged: (value) {
      widget.log.add(value);
      setState(() => _open = value);
    },
    anchor: CloudyButton(
      label: 'Actions',
      onPressed: () => setState(() => _open = !_open),
    ),
    items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
  );
}

/// A palette the app holds, opened by a button.
class _Palette extends StatefulWidget {
  const new(this.log);
  final List<bool> log;
  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  bool _open = false;
  String _query = '';
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyButton(
        label: 'Open palette',
        onPressed: () => setState(() => _open = true),
      ),
      CloudyCommandPalette(
        open: _open,
        onOpenChanged: (value) {
          widget.log.add(value);
          setState(() => _open = value);
        },
        query: _query,
        onQueryChanged: (value) => setState(() => _query = value),
        groups: [
          CloudyPaletteGroup('Go to', [
            CloudyPaletteItem(label: 'Deploys', onPressed: () {}),
          ]),
        ],
        placeholder: 'Search',
      ),
    ],
  );
}

Widget _select() => StatefulBuilder(
  builder: (context, setState) => CloudySelect<String>(
    value: 'eu',
    options: const [
      CloudySelectOption(value: 'eu', label: 'eu-west-2'),
      CloudySelectOption(value: 'us', label: 'us-east-1'),
    ],
    onChanged: (_) {},
  ),
);

void main() {
  for (final (name, back) in [
    ('the back button', _button),
    ('a committed back gesture', _commit),
  ]) {
    group(name, () {
      testWidgets('closes an open menu, the page stays', (tester) async {
        final log = <bool>[];
        await _openSecond(tester, _Menu(log));
        await tester.tap(find.text('Actions'));
        await tester.pumpAndSettle();
        expect(_menuPanel, findsOneWidget);

        await back(tester);
        expect(_second, findsOneWidget, reason: 'the page stays');
        expect(_menuPanel, findsNothing, reason: 'the menu closed');
        // The anchor opened it through the app's own state; back asks the
        // app to close it.
        expect(log, [false]);

        // The next back pops the page.
        await back(tester);
        expect(_second, findsNothing);
        expect(_home, findsOneWidget);
      });

      testWidgets('closes an open select panel, the page stays', (
        tester,
      ) async {
        await _openSecond(tester, _select());
        await tester.tap(find.byType(CloudySelect<String>));
        await tester.pumpAndSettle();
        expect(_selectPanel, findsOneWidget);

        await back(tester);
        expect(_second, findsOneWidget, reason: 'the page stays');
        expect(_selectPanel, findsNothing, reason: 'the panel closed');

        await back(tester);
        expect(_second, findsNothing);
      });

      testWidgets('closes an open palette, the page stays', (tester) async {
        final log = <bool>[];
        await _openSecond(tester, _Palette(log));
        await tester.tap(find.text('Open palette'));
        await tester.pumpAndSettle();
        expect(_palettePanel, findsOneWidget);

        await back(tester);
        expect(_second, findsOneWidget, reason: 'the page stays');
        expect(_palettePanel, findsNothing, reason: 'the palette closed');
        expect(log, [false]);

        await back(tester);
        expect(_second, findsNothing);
      });
    });
  }

  testWidgets('a cancelled back gesture leaves the menu open', (tester) async {
    final log = <bool>[];
    await _openSecond(tester, _Menu(log));
    await tester.tap(find.text('Actions'));
    await tester.pumpAndSettle();

    await _gesture(tester, 'startBackGesture', progress: 0.1);
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.4);
    await _gesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(_menuPanel, findsOneWidget);
    expect(_second, findsOneWidget);
    expect(log, isEmpty, reason: 'nothing asked the menu to close');
  });

  testWidgets('a closed menu leaves back to the navigator', (tester) async {
    await _openSecond(tester, const _Menu([]));
    await _button(tester);
    expect(_second, findsNothing);
    expect(_home, findsOneWidget);
  });
}
