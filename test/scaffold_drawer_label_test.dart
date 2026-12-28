// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyScaffold.drawerLabel names the menu button its drawer puts at the
// top bar's start: the drawn button's screen-reader name, and the
// accessibility label of Apple's leading bar item on iOS 26+, a live rename
// reaching either on the next frame.
import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

const String _navbar = 'cloudy_xui/navbar';

final Finder _menu = barIcon(CloudyIcons.menu);

/// A scaffold whose label the test renames live, as a locale switch would.
class _Host extends StatefulWidget {
  /// Constructs the host.
  // ignore: unnecessary_type_name_in_constructor
  const _Host({required this.label});

  final String label;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late String _label = widget.label;

  /// Renames the menu, the way an app's locale switch would.
  void rename(String value) => setState(() => _label = value);

  @override
  Widget build(BuildContext context) => CloudyScaffold(
    topBar: const CloudyTopBar(title: 'Library'),
    drawer: const Drawer(),
    drawerLabel: _label,
    body: const SizedBox.expand(),
  );
}

/// The drawn menu's name as a screen reader reads it.
String _spoken(WidgetTester tester) => tester
    .getSemantics(
      find.descendant(of: _menu, matching: find.byType(CloudyPress)),
    )
    .label;

/// Apple's leading item as Dart last sent it.
Map<Object?, Object?> _nativeMenu(GlassNative native) =>
    native.bar(_navbar)['menu']! as Map<Object?, Object?>;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('drawerLabel names the drawn menu button', (tester) async {
    sizeWindow(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(barApp(const _Host(label: 'Sections')));
    await tester.pumpAndSettle();
    expect(tester.widget<CloudyPressable>(_menu).semanticLabel, 'Sections');
    expect(_spoken(tester), 'Sections');
    expect(find.bySemanticsLabel('Menu'), findsNothing);
    handle.dispose();
  });

  testWidgets('a live drawerLabel rename reaches the drawn button and its '
      'semantics on the next frame', (tester) async {
    sizeWindow(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      barApp(const _Host(label: 'Menu'), platform: TargetPlatform.macOS),
    );
    await tester.pumpAndSettle();
    expect(_spoken(tester), 'Menu');
    tester.state<_HostState>(find.byType(_Host)).rename('Sections');
    await tester.pump();
    expect(tester.widget<CloudyPressable>(_menu).semanticLabel, 'Sections');
    expect(_spoken(tester), 'Sections');
    expect(find.bySemanticsLabel('Menu'), findsNothing);
    handle.dispose();
  });

  testWidgets("drawerLabel names Apple's leading menu item", (tester) async {
    sizeWindow(tester);
    final native = GlassNative(tester)..install();
    await tester.runAsync(() => cloudyBarGlyphs(const [CloudyIcons.menu]));
    await tester.pumpWidget(barApp(const _Host(label: 'Sections')));
    await tester.pumpAndSettle();
    expect(_nativeMenu(native)['label'], 'Sections');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("a live rename reaches Apple's bar item on the next frame", (
    tester,
  ) async {
    sizeWindow(tester);
    final native = GlassNative(tester)..install();
    await tester.runAsync(() => cloudyBarGlyphs(const [CloudyIcons.menu]));
    await tester.pumpWidget(barApp(const _Host(label: 'Menu')));
    await tester.pumpAndSettle();
    expect(_nativeMenu(native)['label'], 'Menu');
    tester.state<_HostState>(find.byType(_Host)).rename('Sections');
    await tester.pump();
    expect(native.barUpdates[_navbar], hasLength(1));
    expect(_nativeMenu(native)['label'], 'Sections');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
