// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How a menu and a select grow out of their control and close back into it:
// turned round half way, over a list that moves, with a text field's keyboard
// up, and when the control is gone.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/grown.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/hit_ring.dart';

const Key _panel = ValueKey('cloudyMenuPanel');
const Size _window = Size(393, 852);

/// A list whose every row has a menu, over a field, as a message app has it.
class _Page extends StatefulWidget {
  const new({this.reduce = false, this.extra = 0});

  final bool reduce;

  /// How many rows each menu has besides its three.
  final int extra;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final ScrollController list = ScrollController();
  final TextEditingController field = TextEditingController();
  final FocusNode typing = FocusNode();
  final List<String> log = [];
  List<int> rows = [for (var i = 0; i < 40; i++) i];
  int? open;
  bool starred = false;

  @override
  void dispose() {
    list.dispose();
    field.dispose();
    typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduce),
    child: CloudyScreen(
      body: (context, padding) => ListView(
        controller: list,
        padding: padding,
        children: [
          for (final row in rows)
            _Row(
              key: ValueKey(row),
              row: row,
              page: this,
              open: open == row,
              onOpen: (value) => setState(() => open = value ? row : null),
            ),
        ],
      ),
      foot: SizedBox(
        height: 52,
        child: TextField(controller: field, focusNode: typing),
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const new({
    required this.row,
    required this.page,
    required this.open,
    required this.onOpen,
    super.key,
  });

  final int row;
  final _PageState page;
  final bool open;
  final ValueChanged<bool> onOpen;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => page.log.add('row $row'),
            child: Text('Row $row'),
          ),
        ),
        CloudyMenu(
          open: open,
          onOpenChanged: onOpen,
          anchor: CloudyPressable(
            key: ValueKey('more $row'),
            semanticLabel: 'More',
            onPressed: () => onOpen(!open),
            child: const SizedBox.square(dimension: 48),
          ),
          items: [
            CloudyMenuItem(
              label: 'Star',
              checked: page.starred,
              // The page's own state, as an app holds it.
              // ignore: invalid_use_of_protected_member
              onToggled: (on) => page.setState(() => page.starred = on),
            ),
            CloudyMenuItem(
              label: 'Copy',
              onPressed: () => page.log.add('copy $row'),
            ),
            for (var i = 0; i < page.widget.extra; i++)
              CloudyMenuItem(label: 'More $i', onPressed: () {}),
            CloudyMenuItem(
              label: 'Delete',
              danger: true,
              // The page's own state again.
              // ignore: invalid_use_of_protected_member
              onPressed: () => page.setState(
                () => page.rows = [
                  for (final r in page.rows)
                    if (r != row) r,
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Finder _more(int row) => find.byKey(ValueKey('more $row'));

Future<_PageState> _mount(
  WidgetTester tester, {
  bool reduce = false,
  int extra = 0,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _window;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
      home: _Page(reduce: reduce, extra: extra),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state(find.byType(_Page));
}

/// The menu's rectangle now, its card's while it moves.
Rect _card(WidgetTester tester) => tester
    .widget<CloudyGrownPanel>(
      find.byType(CloudyGrownPanel, skipOffstage: false),
    )
    .growth
    .card!;

Offset _corner(WidgetTester tester) => _card(tester).topLeft;

void main() {
  testWidgets('it grows out of its button, and turned round half way it goes '
      'on from its place at its speed, back into the button', (tester) async {
    await _mount(tester);
    final button = tester.getRect(_more(3));
    await tester.tap(_more(3));
    await tester.pump();
    await tester.pump();
    expect(_corner(tester), button.topLeft);
    await tester.pumpAndSettle();
    final whole = _card(tester).width - button.width;
    // Over the button by 3, inside the screen's edge by 8.
    expect(
      tester.getRect(find.byKey(_panel)).topRight,
      const Offset(393 - 8, 0) + Offset(0, button.top - 3),
    );
    await tester.tapAt(const Offset(40, 700));
    await tester.pumpAndSettle();

    // Once more, closed 100 ms in.
    await tester.tap(_more(3));
    await tester.pump();
    await tester.pump();
    double share() => (_card(tester).width - button.width) / whole;

    await tester.pump(const Duration(milliseconds: 84));
    final before = share();
    await tester.pump(const Duration(milliseconds: 16));
    final up = glideFrom(
      travelSpring,
      0,
      1,
      0,
      const Duration(milliseconds: 100),
    );
    // The width is ahead of the spring: what is left of it is squared.
    expect(share(), closeTo(1 - (1 - up.at) * (1 - up.at), 0.002));
    final turned = share();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump();
    expect(share(), closeTo(turned, 0.002));
    // It has the speed it had, comes round within a few frames, and from then
    // on only gets smaller.
    await tester.pump(const Duration(milliseconds: 4));
    expect(share(), inExclusiveRange(turned, turned + (turned - before)));
    final after = <double>[];
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byKey(_panel).evaluate().isEmpty) break;
      after.add(share());
    }
    expect(after.skip(3), isNotEmpty);
    for (final (i, now) in after.indexed.skip(3)) {
      expect(now, lessThan(after[i - 1]), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsNothing);
  });

  testWidgets('it closes into its button wherever the list has it by then, '
      'the list under the finger all the while', (tester) async {
    final page = await _mount(tester);
    await tester.tap(_more(6));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(40, 100));
    await tester.pump();
    // On the closing card, as it covers the button and what is round it.
    final finger = await tester.startGesture(
      tester.getCenter(_more(6)) + const Offset(-10, 10),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await finger.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 16));
    final before = page.list.offset;
    await finger.moveBy(const Offset(0, -60));
    await tester.pump(const Duration(milliseconds: 16));
    expect(page.list.offset, before + 60);
    // Nearly home: the card stands at the moved button.
    await tester.pump(const Duration(milliseconds: 230));
    expect(
      (_corner(tester) - tester.getTopLeft(_more(6))).distance,
      lessThan(4),
    );
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a tap beside it closes it and presses nothing below; the second '
      'half of a double tap on the button leaves it open', (tester) async {
    final page = await _mount(tester);
    await tester.tap(_more(3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    await tester.tapAt(tester.getCenter(find.text('Row 9')));
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.text('Row 9')));
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsNothing);
    expect(page.log, isEmpty);
  });

  testWidgets('a tap on the closing card opens it again and presses nothing '
      'under it', (tester) async {
    final page = await _mount(tester);
    await tester.tap(_more(3));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    // Over the next row, left of every button.
    final at = _corner(tester) + const Offset(20, 80);
    expect(at.dx, lessThan(tester.getTopLeft(_more(4)).dx));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
    expect(page.open, 3);
    expect(page.log, isEmpty);
  });

  testWidgets('a text field keeps focus, words and selection while a finger '
      'opens it, toggles a row and picks one', (tester) async {
    final page = await _mount(tester);
    await tester.showKeyboard(find.byType(TextField));
    page.field.value = const TextEditingValue(
      text: 'half a thought',
      selection: TextSelection(baseOffset: 5, extentOffset: 6),
    );
    await tester.pump();
    final written = page.field.value;
    for (final row in ['Star', 'Copy']) {
      if (find.byKey(_panel).evaluate().isEmpty) await tester.tap(_more(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text(row));
      await tester.pumpAndSettle();
      expect(page.typing.hasFocus, isTrue, reason: row);
      expect(page.field.value, written, reason: row);
    }
    expect(page.log, ['copy 2']);
    expect(page.starred, isTrue);
    // The picked row closed it.
    expect(find.byKey(_panel), findsNothing);
  });

  testWidgets('a row its own menu deletes leaves the panel fading in place, '
      'and nothing behind', (tester) async {
    await _mount(tester);
    final overlay = tester.state<OverlayState>(find.byType(Overlay).first);
    final entries = overlay.context.size;
    await tester.tap(_more(3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    expect(find.byKey(const ValueKey(3)), findsNothing);
    bool fading() => tester.allRenderObjects
        .whereType<RenderBox>()
        .map((box) => box.runtimeType.toString())
        .contains('_RenderGhost');
    await tester.pump(const Duration(milliseconds: 60));
    expect(fading(), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(fading(), isFalse);
    expect(overlay.context.size, entries);
  });

  testWidgets('a frame of the move builds nothing and lays out nothing', (
    tester,
  ) async {
    await _mount(tester);
    await tester.tap(_more(3));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    final built = <String>[];
    debugOnRebuildDirtyWidget = (element, builtOnce) =>
        built.add('${element.widget.runtimeType}');
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugOnRebuildDirtyWidget = null;
    expect(built, isEmpty);
  });

  testWidgets('under reduced motion it stands in its place and fades', (
    tester,
  ) async {
    await _mount(tester, reduce: true);
    await tester.tap(_more(3));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final early = _corner(tester);
    await tester.pumpAndSettle();
    expect(_corner(tester), early);
  });

  testWidgets('at rest a screen reader finds every row where it is drawn', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _mount(tester);
    await tester.tap(_more(3));
    await tester.pumpAndSettle();
    for (final label in ['Star', 'Copy', 'Delete']) {
      final row = find.byKey(ValueKey('cloudyMenuRow:$label'));
      expect(
        semanticsRectInView(tester, tester.getSemantics(row)),
        rectMoreOrLessEquals(tester.getRect(row), epsilon: 0.01),
        reason: label,
      );
    }
    handle.dispose();
  });

  testWidgets('it keeps off the keyboard and the status bar, whatever the page '
      'under it hands its body', (tester) async {
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: 300)
      ..padding = const FakeViewPadding(top: 40);
    await _mount(tester, extra: 5);
    await tester.tap(_more(5));
    await tester.pumpAndSettle();
    final low = tester.getRect(find.byKey(_panel));
    expect(low.bottom, _window.height - 300 - 8);
    expect(low.top, greaterThanOrEqualTo(40 + 8));
  });

  testWidgets('showCloudyMenu runs its row after the menu has let go of back, '
      'and takes focus only from the keys', (tester) async {
    final popped = <Object?>[];
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _window;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => popped.add(
              await Navigator.push<Object?>(
                context,
                CloudyPageRoute(builder: (context) => const _Second()),
              ),
            ),
            child: const Text('Go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    final second = tester.state<_SecondState>(find.byType(_Second));
    second.focus.requestFocus();
    await tester.pump();
    await tester.tap(find.byType(CloudyPressable));
    await tester.pumpAndSettle();
    expect(second.focus.hasFocus, isTrue);
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(popped, ['left']);
    expect(find.byType(_Second), findsNothing);
  });

  testWidgets('the keys open showCloudyMenu on its first row, and Escape gives '
      'focus back', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildCloudyTheme(), home: const _Second()),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    String? focused() => FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<CloudyPressable>()
        ?.semanticLabel;
    expect(focused(), 'Leave');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Leave'), findsNothing);
    expect(focused(), 'Add');
  });
}

class _Second extends StatefulWidget {
  const new();

  @override
  State<_Second> createState() => _SecondState();
}

class _SecondState extends State<_Second> {
  final FocusNode focus = FocusNode();

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, padding) => TextField(focusNode: focus),
    foot: Align(
      alignment: Alignment.bottomLeft,
      heightFactor: 1,
      child: CloudyPressable(
        id: 'add',
        semanticLabel: 'Add',
        onPressed: () => showCloudyMenu(
          context: context,
          from: 'add',
          semanticLabel: 'Add',
          items: [
            const CloudyMenuItem(label: 'Off'),
            CloudyMenuItem(
              label: 'Leave',
              onPressed: () => Navigator.pop(context, 'left'),
            ),
          ],
        ),
        child: const SizedBox.square(dimension: 48),
      ),
    ),
  );
}
