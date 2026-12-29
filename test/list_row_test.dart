// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The list row and what stands in it: a button at its end is no tap on the row
// and is found by a screen reader, the meta line never breaks and gives way in
// its order, and an app's own drawing gets what the generic one gets.
import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {double width = 360, double scale = 1}) =>
    MaterialApp(
      theme: buildCloudyTheme(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

/// What the app knows of one request in a row, and what it heard.
class _Request {
  Object id = 1;
  String what = 'git status';
  CloudyRisk? risk;
  bool judging = false;
  int opened = 0;
  final List<bool> heard = [];
}

void main() {
  testWidgets('a button at its end is pressed alone, by a finger and by a '
      'screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final done = <String>[];
    Widget button(String label) => CloudyPressable(
      onPressed: () => done.add(label),
      semanticLabel: label,
      child: const SizedBox.square(dimension: 40),
    );
    await tester.pumpWidget(
      _app(
        CloudyListRow(
          id: 1,
          title: 'Publish the docs',
          time: 'now',
          note: 'rsync dist',
          onPressed: () => done.add('row'),
          end: Row(
            mainAxisSize: MainAxisSize.min,
            children: [button('Deny'), button('Allow')],
          ),
          below: button('More'),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Allow'));
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.tap(find.text('Publish the docs'));
    expect(done, ['Allow', 'More', 'row']);
    final read = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(read, [
      'Publish the docs, rsync dist, now',
      'Deny',
      'Allow',
      'More',
    ]);
    semantics.dispose();
  });

  testWidgets('a button that has left the row is neither pressed nor heard '
      'while it fades', (tester) async {
    final semantics = tester.ensureSemantics();
    var allowed = 0;
    Widget row({required bool asks}) => _app(
      CloudyListRow(
        title: 'Publish the docs',
        onPressed: () {},
        end: asks
            ? CloudyPressable(
                onPressed: () => allowed++,
                semanticLabel: 'Allow',
                child: const SizedBox.square(dimension: 40),
              )
            : null,
      ),
    );
    await tester.pumpWidget(row(asks: true));
    final at = tester.getCenter(find.bySemanticsLabel('Allow'));
    await tester.tapAt(at);
    expect(allowed, 1);
    await tester.pumpWidget(row(asks: false));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(CloudyPressable), findsNWidgets(2), reason: 'it fades');
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.label.isNotEmpty) node.label,
      ],
      ['Publish the docs'],
    );
    await tester.tapAt(at);
    expect(allowed, 1);
    await tester.pumpAndSettle();
    expect(find.byType(CloudyPressable), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a request is answered in its row only while the row shows all '
      'of it and nobody warns of it', (tester) async {
    final semantics = tester.ensureSemantics();
    const long =
        'npm run build && npm run check && rsync -a --delete dist/ '
        'docs@web:/srv/docs && ssh web rm -rf /srv/old';
    CloudyRisk risk(CloudyRiskLevel level) => CloudyRisk(level, 'Why.');
    final cases = <(String, String, CloudyRisk?, bool)>[
      ('whole', 'git status', null, true),
      ('judged safe', 'git status', risk(CloudyRiskLevel.safe), true),
      ('cut', long, null, false),
      ('warned of', 'git status', risk(CloudyRiskLevel.caution), false),
      ('for good', 'git status', risk(CloudyRiskLevel.notUndone), false),
      ('with a hidden sign', 'git \u{202E}status', null, false),
    ];
    for (final (name, what, risk, offers) in cases) {
      final answers = <bool>[];
      await tester.pumpWidget(
        _app(
          CloudyListRow(
            key: UniqueKey(),
            title: 'Publish the docs',
            ask: CloudyRowAsk(
              id: name,
              tool: 'Bash',
              what: what,
              risk: risk,
              onAnswer: ({required allowed}) => answers.add(allowed),
            ),
            onPressed: () {},
          ),
        ),
      );
      final allow = find.bySemanticsLabel('Allow');
      expect(allow, offers ? findsOneWidget : findsNothing, reason: name);
      // It has to have stood there for a while.
      await tester.pump(const Duration(milliseconds: 600));
      final row = tester.getRect(find.byType(CloudyListRow));
      for (var x = row.left + 4; x < row.right; x += 8) {
        await tester.tapAt(Offset(x, row.top + 50));
      }
      expect(answers.contains(true), offers, reason: name);
      await tester.pumpAndSettle();
    }
    semantics.dispose();
  });

  group('while a judgement of a request is still to come', () {
    const frame = Duration(milliseconds: 16);
    const caution = CloudyRisk(CloudyRiskLevel.caution, 'Why.');
    late _Request asked;
    late StateSetter change;

    Future<void> show(WidgetTester tester, _Request request) async {
      asked = request;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            key: UniqueKey(),
            builder: (context, setState) {
              change = setState;
              return CloudyListRow(
                title: 'Publish the docs',
                ask: CloudyRowAsk(
                  id: asked.id,
                  tool: 'Bash',
                  what: asked.what,
                  risk: asked.risk,
                  judging: asked.judging,
                  onAnswer: ({required allowed}) => asked.heard.add(allowed),
                ),
                onPressed: () => asked.opened++,
              );
            },
          ),
        ),
      );
    }

    Future<void> run(WidgetTester tester, int ms) async {
      for (var at = 0; at < ms; at += 16) {
        await tester.pump(frame);
      }
    }

    // Allow stands last in the row, whatever it says.
    final buttons = find.byType(CloudyButton);

    void read(WidgetTester tester, String label) =>
        tester.binding.platformDispatcher.onSemanticsActionEvent!(
          SemanticsActionEvent(
            type: SemanticsAction.tap,
            nodeId: tester
                .getSemantics(find.bySemanticsLabel(RegExp('^$label')))
                .id,
            viewId: tester.view.viewId,
          ),
        );

    // Goes through all that takes the focus and presses Enter on Allow alone.
    Future<bool> enter(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final on = FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<CloudyButton>()
            ?.semanticLabel;
        if (!(on?.startsWith('Allow') ?? false)) continue;
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        return true;
      }
      return false;
    }

    testWidgets('no finger, key or screen reader allows it, and Deny works', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await show(tester, _Request()..judging = true);
      await run(tester, 1200);
      await tester.tapAt(tester.getCenter(buttons.last));
      read(tester, 'Allow');
      await enter(tester);
      await run(tester, 1200);
      expect(asked.heard, isEmpty);
      expect(asked.opened, 0);
      await tester.tap(find.bySemanticsLabel('Deny'));
      expect(asked.heard, [false]);
      semantics.dispose();
    });

    testWidgets('no press slips through as it ends, however the app says it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final ends = <String, (List<VoidCallback>, bool)>{
        'judged, then warned of': (
          [() => asked.judging = false, () => asked.risk = caution],
          false,
        ),
        'warned of, then judged': (
          [() => asked.risk = caution, () => asked.judging = false],
          false,
        ),
        'found safe': (
          [
            () => asked
              ..judging = false
              ..risk = const CloudyRisk(CloudyRiskLevel.safe, 'It reads.'),
          ],
          true,
        ),
        'taken back without one': ([() => asked.judging = false], true),
        'judged once more': (
          [() => asked.judging = false, () => asked.judging = true],
          false,
        ),
        'another request, judged as well': ([() => asked.id = 2], false),
      };
      for (final MapEntry(key: name, value: (says, opens)) in ends.entries) {
        await show(tester, _Request()..judging = true);
        await run(tester, 1200);
        final at = tester.getCenter(buttons.last);
        final early = await tester.startGesture(at);
        for (final say in says) {
          change(say);
          // Before the frame that draws it, and after.
          await tester.tapAt(at);
          await tester.pump(frame);
          await tester.tapAt(at);
          await enter(tester);
          await tester.pump(frame);
        }
        expect(asked.heard, isEmpty, reason: name);
        await run(tester, 1200);
        await early.up();
        await tester.pump(frame);
        expect(asked.heard, isEmpty, reason: '$name, a finger that was down');
        await tester.tapAt(at);
        expect(asked.heard, [if (opens) true], reason: name);
      }
      semantics.dispose();
    });

    testWidgets('one that begins, and a warning, stop a press in their frame', (
      tester,
    ) async {
      for (final (name, say) in <(String, VoidCallback)>[
        ('a judgement', () => asked.judging = true),
        ('a warning', () => asked.risk = caution),
      ]) {
        await show(tester, _Request());
        await run(tester, 1200);
        change(say);
        await tester.tapAt(tester.getCenter(buttons.last));
        await tester.pump(frame);
        expect(asked.heard, isEmpty, reason: name);
      }
    });

    testWidgets('a key allows nothing the row does not show whole, or has '
        'just been warned of', (tester) async {
      await show(
        tester,
        _Request()..what = 'rsync -a dist/ docs@web:/srv ' * 6,
      );
      await run(tester, 1200);
      await enter(tester);
      await tester.pump(frame);
      expect(asked.heard, isEmpty, reason: 'cut');

      await show(tester, _Request());
      await run(tester, 1200);
      change(() => asked.risk = caution);
      await tester.pump(frame);
      // They still fade.
      expect(buttons, findsNWidgets(2));
      await enter(tester);
      await tester.pump(frame);
      expect(asked.heard, isEmpty, reason: 'warned of');

      await show(tester, _Request());
      await run(tester, 1200);
      expect(await enter(tester), isTrue);
      expect(asked.heard, [true]);
    });
  });

  testWidgets('its height follows a button that grows', (tester) async {
    Widget row(double height) => _app(
      CloudyListRow(
        title: 'A row',
        onPressed: () {},
        end: SizedBox(width: 40, height: height),
        below: SizedBox(height: height),
      ),
    );
    await tester.pumpWidget(row(40));
    final before = tester.getSize(find.byType(CloudyListRow)).height;
    await tester.pumpWidget(row(100));
    expect(
      tester.getSize(find.byType(CloudyListRow)).height,
      greaterThan(before + 60),
    );
  });

  testWidgets('a meta line gives way in its order and never overflows', (
    tester,
  ) async {
    // Which parts stand there, and how wide each is.
    Future<Map<String, double>> at(double width, {double scale = 1}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          const CloudyOneLine(
            parts: [
              CloudyLinePart(gives: 2, least: 60, child: Text('account name')),
              CloudyLinePart(least: 60, child: Text('folder name')),
              CloudyLinePart(gives: 1, least: 60, child: Text('branch name')),
              CloudyLinePart.end(
                child: SizedBox(key: ValueKey('ring'), width: 14, height: 14),
              ),
            ],
          ),
          width: width,
          scale: scale,
        ),
      );
      final line = tester.renderObject<RenderBox>(find.byType(CloudyOneLine));
      final there = <String, double>{};
      line.visitChildren((child) {
        if (!line.paintsChild(child)) return;
        final text = child is RenderParagraph
            ? child.text.toPlainText().split(' ').first
            : 'ring';
        there[text] = (child as RenderBox).size.width;
      });
      expect(tester.takeException(), isNull);
      return there;
    }

    final wide = await at(500);
    expect(wide.keys, ['account', 'folder', 'branch', 'ring']);
    final room = wide.values.reduce((a, b) => a + b) + 3 * 12;
    // Twelve short: they stand closer, and no word is cut for it.
    expect(await at(room - 12), wide);
    // Twenty short: only the first in the order gets narrower.
    final short = await at(room - 20);
    expect(short['folder'], lessThan(wide['folder']!));
    expect(short['branch'], wide['branch']);
    expect(short['account'], wide['account']);
    // Three times 60, the ring and three spaces at their closest are 218: below
    // that they leave one by one.
    expect((await at(218)).keys, ['account', 'folder', 'branch', 'ring']);
    expect((await at(200)).keys, ['account', 'branch', 'ring']);
    expect((await at(120)).keys, ['account', 'ring']);
    expect((await at(60)).keys, ['ring']);
    expect((await at(6)).keys, ['ring']);
    await at(200, scale: 3);
  });

  testWidgets('a drawing of the app gets the state, its size at the text size '
      'and whether it is from now', (tester) async {
    final told = <(CloudyMarkState, double, bool)>[];
    Widget draws(
      BuildContext _,
      CloudyMarkState state,
      double size, {
      required bool stale,
    }) {
      told.add((state, size, stale));
      return const SizedBox.expand();
    }

    await tester.pumpWidget(
      _app(
        CloudyMarkDrawing(
          mark: draws,
          child: const Align(
            child: CloudyStateMark(CloudyMarkState.stopped, stale: true),
          ),
        ),
        scale: 1.5,
      ),
    );
    expect(told, [(CloudyMarkState.stopped, 30, true)]);
  });
}
