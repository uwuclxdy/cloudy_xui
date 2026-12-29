// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Where the buttons of a notice, a setting and a card stand: at the end edge,
// on the line of their words where there is room, and never over a word or
// before one.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Where a button stands to the words: level with the only line, with the
/// middle of both, or under them.
enum _On { line, both, foot }

Widget _app(
  Widget child, {
  double width = 377,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(393, 852),
      textScaler: TextScaler.linear(scale),
    ),
    child: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

Widget _button(String label, [VoidCallback? onPressed]) => CloudyButton(
  key: ValueKey(label),
  label: label,
  onPressed: onPressed ?? () {},
);

/// Every text under [root] that belongs to no button, and where it is.
Map<String, Rect> _words(WidgetTester tester, Finder root) => {
  for (final element
      in find.descendant(of: root, matching: find.byType(Text)).evaluate())
    if (element.findAncestorWidgetOfExactType<CloudyButton>() == null)
      (element.widget as Text).data!: tester.getRect(
        find.byElementPredicate((other) => other == element),
      ),
};

List<Rect> _buttons(WidgetTester tester) => [
  for (final element in find.byType(CloudyButton).evaluate())
    tester.getRect(find.byElementPredicate((other) => other == element)),
];

void main() {
  const older = 'Older sessions could not be read';
  const refused = 'The computer refused the last message';
  const watch = 'This phone may only watch.';
  const disk = 'Disk 2 of 4 stopped at 03:12. The backup is whole.';

  testWidgets('a notice puts its button beside all of its words or under all '
      'of them, and no word breaks anew or lies under it', (tester) async {
    Widget notice(String? title, String body, List<String> buttons) =>
        CloudyNotices(
          notices: [
            CloudyCallout(
              title: title,
              body: body,
              actions: [for (final label in buttons) _button(label)],
            ),
          ],
        );
    Widget callout(String? title, String body, List<String> buttons) =>
        CloudyCallout(
          title: title,
          body: body,
          strip: title == null,
          actions: [for (final label in buttons) _button(label)],
        );
    Widget closed(String? title, String body, List<String> buttons) =>
        CloudyCallout(
          title: title,
          body: body,
          onDismiss: () {},
          dismissLabel: 'Dismiss',
          actions: [for (final label in buttons) _button(label)],
        );
    for (final (form, title, body, buttons, width, scale, on)
        in <
          (
            Widget Function(String?, String, List<String>),
            String?,
            String,
            List<String>,
            double,
            double,
            _On,
          )
        >[
          (notice, null, older, ['Try again'], 377, 1, _On.line),
          (callout, null, older, ['Try again'], 377, 1, _On.line),
          (notice, null, older, ['Try again'], 344, 1, _On.foot),
          (notice, null, older, ['Try again'], 344, 1.3, _On.foot),
          (callout, null, older, ['Try again'], 377, 2, _On.foot),
          (
            notice,
            'A disk has failed',
            disk,
            ['Take it out'],
            377,
            1,
            _On.foot,
          ),
          (
            callout,
            'A disk has failed',
            disk,
            ['Take it out'],
            344,
            1.3,
            _On.foot,
          ),
          (callout, 'A disk failed', watch, ['Try again'], 377, 1, _On.both),
          (notice, 'A disk failed', watch, ['Try again'], 377, 1, _On.both),
          (closed, 'A disk failed', watch, ['Update'], 377, 1, _On.foot),
          (closed, null, watch, ['Update'], 377, 1, _On.line),
          (callout, refused, watch, ['Try again'], 377, 1, _On.foot),
          (notice, refused, watch, ['Try again'], 377, 1, _On.foot),
          (callout, 'Two ways', watch, ['Update', 'Later'], 377, 1, _On.both),
          (callout, refused, watch, ['Update', 'Later'], 344, 1, _On.foot),
        ]) {
      final reason = '$title, $body, $buttons at $width x $scale';
      final block = find.byType(SizedBox).first;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(form(title, body, const []), width: width, scale: scale),
      );
      final alone = _words(tester, block);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(
            form(title, body, buttons),
            width: width,
            scale: scale,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        final words = _words(tester, block);
        expect(
          {for (final MapEntry(:key, :value) in words.entries) key: value.size},
          {for (final MapEntry(:key, :value) in alone.entries) key: value.size},
          reason: reason,
        );
        final stand = _buttons(tester);
        final last = stand.last;
        for (final button in stand) {
          for (final text in words.values) {
            expect(
              button.deflate(precisionErrorTolerance).overlaps(text),
              isFalse,
              reason: reason,
            );
          }
        }
        final line = switch (on) {
          _On.line => words[body]!.center.dy,
          _On.both => (words[title]!.top + words[body]!.bottom) / 2,
          _On.foot => null,
        };
        if (line == null) {
          final lowest = words.values
              .map((text) => text.bottom)
              .reduce((a, b) => a > b ? a : b);
          expect(stand.first.top, greaterThan(lowest), reason: reason);
        } else {
          expect(last.center.dy, moreOrLessEquals(line, epsilon: 0.6));
        }
        // The cross holds the edge of the only line, 8 clear of the button.
        final edge = form == closed && on == _On.line ? 52.0 : 6.0;
        expect(
          direction == TextDirection.ltr ? width - last.right : last.left,
          moreOrLessEquals(edge, epsilon: 0.01),
          reason: reason,
        );
      }
    }
  });

  testWidgets('a notice of one line is one line high with its button', (
    tester,
  ) async {
    Future<double> high(List<Widget> actions) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          CloudyNotices(
            notices: [CloudyCallout(body: older, actions: actions)],
          ),
        ),
      );
      return tester.getSize(find.byType(CloudyNotices)).height;
    }

    expect(await high([_button('Try again')]), await high(const []));
  });

  testWidgets('in the notice that opens a stack the button is its own: it runs '
      'and opens nothing', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        CloudyNotices(
          notices: [
            CloudyCallout(
              variant: CloudyCalloutVariant.danger,
              title: 'A disk has failed',
              body: disk,
              actions: [_button('Take it out', () => pressed++)],
            ),
            const CloudyCallout(title: 'An update is ready', body: 'Once.'),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Take it out'));
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(find.text('An update is ready'), findsNothing);
    // Any of its words opens it, the reason too.
    await tester.tapAt(tester.getCenter(find.text(disk)));
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(find.text('An update is ready'), findsOneWidget);
  });

  testWidgets('a reader hears all the words before the button that stands '
      'beside the first of them', (tester) async {
    final handle = tester.ensureSemantics();
    Widget card() => CloudyCard(
      title: const CloudyCardTitle('nightly'),
      titleAction: _button('Take it out'),
      child: const Text(disk, style: CloudyType.note),
    );
    CloudyCallout callout({bool page = false}) => CloudyCallout(
      title: 'nightly',
      body: disk,
      pageNotice: page,
      actions: [_button('Take it out')],
    );
    for (final direction in TextDirection.values) {
      for (final (form, together) in [
        (card(), false),
        (callout(), false),
        (CloudyNotices(notices: [callout()]), false),
        // A live region is one post: its words are one label.
        (callout(page: true), true),
        (CloudyNotices(notices: [callout(page: true)]), true),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(form, direction: direction));
        await tester.pumpAndSettle();
        expect(
          [
            for (final node
                in tester.semantics.simulatedAccessibilityTraversal())
              if (node.label.isNotEmpty) node.label,
          ],
          [
            if (together) 'nightly\n$disk' else ...['nightly', disk],
            'Take it out',
          ],
          reason: '$form $direction',
        );
      }
    }
    handle.dispose();
  });

  testWidgets('a button whose line gets longer goes straight down to its own '
      'line, one way and in steps no eye trips over, and back when turned '
      'round half way', (tester) async {
    Future<void> show(String body) => tester.pumpWidget(
      _app(
        CloudyCallout(
          title: 'A disk failed',
          body: body,
          actions: [_button('Try again')],
        ),
      ),
    );
    await show(watch);
    final button = find.byType(CloudyButton);
    final start = tester.getTopLeft(button);
    Future<Offset> run(String body, double sign, {int frames = 60}) async {
      await show(body);
      var last = tester.getTopLeft(button);
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = tester.getTopLeft(button);
        expect(now.dx, start.dx);
        expect((now.dy - last.dy) * sign, greaterThanOrEqualTo(-0.01));
        // The spring's fastest frame moves an eighth of its way.
        expect((now.dy - last.dy).abs(), lessThan(9));
        final notice = tester.getRect(find.byType(CloudyCallout));
        expect(tester.getRect(button).bottom, lessThanOrEqualTo(notice.bottom));
        last = now;
      }
      return last;
    }

    final low = await run('$disk $disk', 1);
    expect(low.dy, greaterThan(start.dy + 20));
    expect(tester.hasRunningAnimations, isFalse);
    expect((await run(watch, -1)).dy, moreOrLessEquals(start.dy));
    final half = await run('$disk $disk', 1, frames: 5);
    expect(half.dy, inExclusiveRange(start.dy + 1, low.dy - 1));
    await show(watch);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(button).dy, moreOrLessEquals(start.dy));
  });

  testWidgets("a setting's button that gets too long for its place goes under "
      'the label in small steps, and the label makes way in small steps too', (
    tester,
  ) async {
    Future<void> show(String label) => tester.pumpWidget(
      _app(
        CloudyBlock(
          children: [
            CloudySettingRow(
              label: refused,
              control: CloudyButton(label: label, onPressed: () {}),
            ),
          ],
        ),
      ),
    );
    await show('Go');
    final button = find.byType(CloudyButton);
    final words = find.text(refused);
    double endOf(Finder it) => tester.getRect(it).right;
    final edge = endOf(button);
    for (final (label, under) in [
      ('Send a test to each of them', true),
      ('Go', false),
    ]) {
      var (last, text) = (tester.getRect(button), tester.getRect(words));
      await show(label);
      for (var i = 0; i < 60; i++) {
        final (now, said) = (tester.getRect(button), tester.getRect(words));
        expect(endOf(button), edge);
        expect((now.top - last.top).abs(), lessThan(8), reason: '$label $i');
        expect((said.top - text.top).abs(), lessThan(3), reason: '$label $i');
        (last, text) = (now, said);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.hasRunningAnimations, isFalse);
      expect(last.top >= text.bottom, under);
    }
  });

  testWidgets('nothing in a card comes after its buttons, whatever has room, '
      'and a parent that asks for its height gets the one it takes', (
    tester,
  ) async {
    // Room for the longest card at the largest text.
    tester.view.physicalSize = const Size(800, 1200) * 3;
    addTearDown(tester.view.reset);
    const long = 'nightly backup of the studio';
    for (final (title, action, hint, actions) in [
      ('nightly', 'Try again', null, <String>[]),
      (long, 'Try the backup again', null, <String>[]),
      (long, 'Try the backup again', '41 GB', <String>[]),
      (long, null, 'Edited 3 minutes ago', ['Discard draft', 'Delete project']),
      (long, 'Try the backup again', '3 comments', ['Discard', 'Delete']),
    ]) {
      for (final width in [240.0, 344.0, 377.0, 600.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          for (final direction in TextDirection.values) {
            final reason = '$title $actions at $width x $scale';
            final card = CloudyCard(
              title: CloudyCardTitle(title, pills: const [CloudyTag('failed')]),
              titleAction: action == null ? null : _button(action),
              hint: hint,
              actions: [for (final label in actions) _button(label)],
              child: const Text(disk, style: CloudyType.note),
            );
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(
              _app(
                IntrinsicHeight(child: card),
                width: width,
                scale: scale,
                direction: direction,
              ),
            );
            expect(tester.takeException(), isNull, reason: reason);
            final asked = tester.getSize(find.byType(CloudyCard)).height;
            await tester.pumpWidget(
              _app(card, width: width, scale: scale, direction: direction),
            );
            final all = tester.getRect(find.byType(CloudyCard));
            expect(all.height, moreOrLessEquals(asked), reason: reason);
            final text = tester.getRect(find.text(disk));
            final words = _words(tester, find.byType(CloudyCard)).values;
            var beside = false;
            for (final (i, button) in _buttons(tester).indexed) {
              final onTitle = i == 0 && button.bottom < text.top;
              beside = beside || onTitle;
              if (!onTitle) {
                expect(button.top, greaterThan(text.bottom), reason: reason);
              }
              expect(
                all.expandToInclude(button),
                all,
                reason: '$reason $button',
              );
              for (final word in words) {
                expect(button.overlaps(word), isFalse, reason: reason);
              }
            }
            if (title == 'nightly' && width > 300 && scale < 2) {
              expect(beside, isTrue, reason: reason);
            }
            final last = _buttons(tester).last;
            expect(
              direction == TextDirection.ltr
                  ? all.right - last.right
                  : last.left - all.left,
              moreOrLessEquals(CloudySpace.inset, epsilon: 0.01),
              reason: reason,
            );
          }
        }
      }
    }
  });

  testWidgets("a button among a title's pills is reported once, whatever it is "
      'wrapped in; a tag that is pressed is none', (tester) async {
    final errors = <String>[];
    final prior = FlutterError.onError;
    FlutterError.onError = (details) => errors.add('${details.exception}');
    try {
      for (final pill in [
        CloudyTag('live', onTap: () {}),
        Padding(padding: EdgeInsets.zero, child: _button('Try again')),
      ]) {
        for (var i = 0; i < 2; i++) {
          await tester.pumpWidget(
            _app(CloudyCard(child: CloudyCardTitle('nightly', pills: [pill]))),
          );
        }
      }
    } finally {
      FlutterError.onError = prior;
    }
    expect(errors, hasLength(1));
  });

  testWidgets('a choice with no room beside its label keeps its own width at '
      'the end edge, and fills the row when it needs more', (tester) async {
    for (final (words, fills) in [
      (['Off', 'Daily', 'Weekly'], false),
      (['Never', 'Only when it has failed', 'Every single time'], true),
    ]) {
      Widget choice() => CloudySegmented(
        segments: words,
        selectedIndex: 1,
        onSelected: (_) {},
      );
      await tester.pumpWidget(
        _app(Align(alignment: Alignment.topLeft, child: choice()), width: 700),
      );
      final own = tester.getSize(find.byType(CloudySegmented)).width;
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          _app(
            CloudyBlock(
              children: [
                CloudySettingRow(
                  label: 'Send a summary of what changed overnight',
                  control: choice(),
                ),
              ],
            ),
            direction: direction,
          ),
        );
        await tester.pumpAndSettle();
        final label = tester.getRect(
          find.text('Send a summary of what changed overnight'),
        );
        final stands = tester.getRect(find.byType(CloudySegmented));
        expect(stands.top, greaterThanOrEqualTo(label.bottom));
        expect(stands.width, fills ? 377 - 18 : own);
        expect(
          direction == TextDirection.ltr ? 377 - stands.right : stands.left,
          moreOrLessEquals(CloudySpace.nested),
        );
      }
    }
  });
}
