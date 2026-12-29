// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Rows pushed aside: a drag never runs an action and never takes what belongs
// to the page or the phone, an action runs once and for its own row, and a row
// that stands aside does not open.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Mails extends StatefulWidget {
  const _Mails();

  @override
  State<_Mails> createState() => _MailsState();
}

class _MailsState extends State<_Mails> {
  final List<String> done = [];
  double page = 0;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Material(
      // The page's own sideways drag, as a side menu has one.
      child: GestureDetector(
        onHorizontalDragUpdate: (details) => page += details.primaryDelta!,
        child: ListView(
          children: [
            for (final mail in ['a', 'b', 'c'])
              CloudySwipeActions(
                end: [
                  for (final label in ['Archive', 'Delete'])
                    CloudySwipeAction(
                      icon: CloudyIcons.trash,
                      label: label,
                      onPressed: () => done.add('$label $mail'),
                    ),
                ],
                child: CloudyListRow(
                  title: 'Mail $mail',
                  onPressed: () => done.add('open $mail'),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<_MailsState> _pump(WidgetTester tester) async {
  await tester.pumpWidget(const _Mails());
  return tester.state(find.byType(_Mails));
}

double _left(WidgetTester tester, String mail) =>
    tester.getTopLeft(find.text('Mail $mail')).dx;

Future<void> _push(WidgetTester tester, String mail, double by) async {
  await tester.dragFrom(
    tester.getCenter(find.text('Mail $mail')) + const Offset(40, 0),
    Offset(by, 0),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a push uncovers the actions of that row and runs none', (
    tester,
  ) async {
    final mails = await _pump(tester);
    final before = _left(tester, 'b');
    await _push(tester, 'b', -600);
    expect(mails.done, isEmpty);
    expect(mails.page, 0);
    expect(_left(tester, 'b'), lessThan(before - 100));
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(mails.done, ['Delete b']);
    expect(_left(tester, 'b'), before);
  });

  testWidgets('an action that takes the row out of its list sends it off from '
      'where the finger left it, at once', (tester) async {
    final rows = ['a', 'b', 'c'];
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CloudyGlideList<String>(
                items: rows,
                idOf: (mail) => mail,
                builder: (context, mail) => CloudySwipeActions(
                  end: [
                    CloudySwipeAction(
                      icon: CloudyIcons.trash,
                      label: 'Archive',
                      onPressed: () => set(() => rows.remove(mail)),
                    ),
                  ],
                  child: CloudyListRow(title: 'Mail $mail', onPressed: () {}),
                ),
              );
            },
          ),
        ),
      ),
    );
    await _push(tester, 'b', -200);
    final aside = _left(tester, 'b');
    final under = tester.getTopLeft(find.text('Mail c')).dy;
    await tester.tap(find.text('Archive'));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.text('Mail b').evaluate().isEmpty) break;
      expect(_left(tester, 'b'), lessThanOrEqualTo(aside), reason: '$i');
    }
    // The room closes in the same moment, not once the list has rested.
    expect(tester.getTopLeft(find.text('Mail c')).dy, lessThan(under - 10));
    await tester.pumpAndSettle();
    expect(find.text('Mail b'), findsNothing);

    // The one that is taken back stands in its place again.
    set(() => rows.insert(1, 'b'));
    await tester.pumpAndSettle();
    expect(_left(tester, 'b'), _left(tester, 'a'));
  });

  testWidgets('another row that opens, or a tap on this one, closes it', (
    tester,
  ) async {
    final mails = await _pump(tester);
    final before = _left(tester, 'a');
    await _push(tester, 'a', -200);
    await _push(tester, 'c', -200);
    expect(_left(tester, 'a'), before);
    expect(_left(tester, 'c'), lessThan(before));
    await tester.tapAt(Offset(100, tester.getCenter(find.text('Mail c')).dy));
    await tester.pumpAndSettle();
    expect(_left(tester, 'c'), before);
    expect(mails.done, isEmpty);
  });

  testWidgets('a drag that uncovers nothing goes to the page, and one from '
      'the edge of the screen to the phone', (tester) async {
    // The strip the phone keeps for its back gesture.
    tester.view
      ..devicePixelRatio = 1
      ..systemGestureInsets = const FakeViewPadding(left: 24, right: 24);
    addTearDown(tester.view.reset);
    final mails = await _pump(tester);
    final before = _left(tester, 'a');
    final middle = tester.getCenter(find.text('Mail a'));
    await tester.dragFrom(middle, const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(mails.page, greaterThan(90));
    expect(_left(tester, 'a'), before);
    final width = tester.getSize(find.byType(ListView)).width;
    final edge = await tester.startGesture(Offset(width - 4, middle.dy));
    await edge.moveBy(const Offset(-30, 0));
    await edge.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(_left(tester, 'a'), before);
    await edge.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a screen reader and a keyboard reach the actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final mails = await _pump(tester);
    final row = tester.getSemantics(find.bySemanticsLabel(RegExp('^Mail b')));
    final data = row.getSemanticsData();
    final delete = data.customSemanticsActionIds!.firstWhere(
      (id) => CustomSemanticsAction.getAction(id)!.label == 'Delete',
    );
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        viewId: tester.view.viewId,
        nodeId: row.id,
        arguments: delete,
      ),
    );
    await tester.pumpAndSettle();
    expect(mails.done, ['Delete b']);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(mails.done, ['Delete b', 'Archive a']);
    semantics.dispose();
  });
}
