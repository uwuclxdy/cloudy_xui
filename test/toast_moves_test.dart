// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast stack moves every toast it shifts over time, never in one frame
// (no visible hard cut): an older toast making room for a newer one, and the
// toasts closing the gap a dismissed toast leaves. Each move only goes one
// way, settles on the stack's layout (8px apart, the newest 24px up), and no
// frame carries more than a third of it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _page = find.byKey(const ValueKey('page'));
final Finder _body = find.byKey(const ValueKey('cloudyToastBody'));
final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));

const _frame = Duration(milliseconds: 16);

Widget _app() => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: const SizedBox(key: ValueKey('page')),
);

Finder _toast(String title) =>
    find.ancestor(of: find.text(title), matching: _body);

Rect _rect(WidgetTester tester, String title) => tester.getRect(_toast(title));

void _show(WidgetTester tester, String title) => CloudyToast.show(
  tester.element(_page),
  title: title,
  message: 'Production updated to v3.2.1.',
);

/// [title]'s top edge each frame from before [act] until it has held still
/// for 15 frames (240ms: longer than a dismissed toast's 108ms fade, which
/// moves nothing before the gap closes).
Future<List<double>> _track(
  WidgetTester tester,
  String title,
  Future<void> Function() act,
) async {
  final samples = <double>[_rect(tester, title).top];
  await act();
  await tester.pump();
  samples.add(_rect(tester, title).top);
  for (var i = 0; i < 120; i++) {
    await tester.pump(_frame);
    samples.add(_rect(tester, title).top);
    final n = samples.length;
    if (n > 15 && samples.sublist(n - 15).toSet().length == 1) break;
  }
  return samples;
}

/// Asserts [samples] move one way by [total] in all, no frame over a third.
void _expectGlide(List<double> samples, double total) {
  final moved = samples.last - samples.first;
  expect(moved, closeTo(total, 0.01), reason: 'the whole move: $samples');
  for (var i = 1; i < samples.length; i++) {
    final step = (samples[i] - samples[i - 1]) * total.sign;
    expect(step, greaterThanOrEqualTo(-0.01), reason: 'one way: $samples');
    expect(
      step,
      lessThanOrEqualTo(total.abs() / 3),
      reason: 'frame $i carries too much: $samples',
    );
  }
}

void main() {
  testWidgets('an older toast rises over time to make room for a newer one', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    _show(tester, 'first');
    await tester.pumpAndSettle();
    final samples = await _track(
      tester,
      'first',
      () async => _show(tester, 'second'),
    );
    await tester.pumpAndSettle();
    final first = _rect(tester, 'first');
    final second = _rect(tester, 'second');
    expect(second.top - first.bottom, 8);
    // It rises by the newer toast's height and the 8px gap.
    _expectGlide(samples, -(second.height + 8));
  });

  testWidgets('a dismissed middle toast leaves a gap the one above closes '
      'over time', (tester) async {
    await tester.pumpWidget(_app());
    for (final title in ['first', 'second', 'third']) {
      _show(tester, title);
      await tester.pumpAndSettle();
    }
    final middle = _rect(tester, 'second');
    final close = find.descendant(of: _toast('second'), matching: _close);
    final samples = await _track(tester, 'first', () => tester.tap(close));
    await tester.pumpAndSettle();
    expect(_toast('second'), findsNothing);
    final first = _rect(tester, 'first');
    final third = _rect(tester, 'third');
    expect(third.top - first.bottom, 8);
    // It drops by the dismissed toast's height and its gap.
    _expectGlide(samples, middle.height + 8);
  });
}
