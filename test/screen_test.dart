// The phone page: what stands at its edges, in a wide window, and over a
// keyboard.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _head = Key('head');
const _row = Key('row');
const _foot = Key('foot');

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  FakeViewPadding padding = FakeViewPadding.zero,
  FakeViewPadding insets = FakeViewPadding.zero,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = padding
    ..viewInsets = insets;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: CloudyScreen(
        head: const SizedBox(key: _head, height: 20),
        body: (context, padding) => ListView(
          padding: padding,
          children: const [
            SizedBox(key: _row, height: 40),
            SizedBox(height: 4000),
          ],
        ),
        foot: const SizedBox(key: _foot, height: 52),
      ),
    ),
  );
}

void main() {
  testWidgets('on a phone the head clears the status bar and the foot the '
      'gesture bar, then the keyboard', (tester) async {
    const bars = FakeViewPadding(top: 36, bottom: 16);
    await _pump(tester, const Size(393, 852), padding: bars);
    expect(
      tester.getRect(find.byKey(_head)),
      const Rect.fromLTWH(0, 36, 393, 52),
    );
    expect(
      tester.getRect(find.byKey(_row)),
      const Rect.fromLTWH(8, 92, 377, 40),
    );
    expect(
      tester.getRect(find.byKey(_foot)),
      const Rect.fromLTWH(8, 776, 377, 52),
    );
    await _pump(
      tester,
      const Size(393, 852),
      padding: const FakeViewPadding(top: 36),
      insets: const FakeViewPadding(bottom: 300),
    );
    expect(
      tester.getRect(find.byKey(_foot)),
      const Rect.fromLTWH(8, 492, 377, 52),
    );
  });

  testWidgets('in a wide window the content keeps a column of the same sizes '
      'and scrolls from anywhere', (tester) async {
    await _pump(tester, const Size(1280, 800));
    // 528 of text and 20 on both sides, centred: (1280 - 568) / 2 = 356.
    expect(
      tester.getRect(find.byKey(_head)),
      const Rect.fromLTWH(356, 0, 568, 52),
    );
    expect(
      tester.getRect(find.byKey(_row)),
      const Rect.fromLTWH(364, 56, 552, 40),
    );
    expect(tester.getRect(find.byKey(_foot)).left, 364);
    await tester.dragFrom(const Offset(20, 400), const Offset(0, -30));
    await tester.pump();
    expect(tester.getRect(find.byKey(_row)).top, lessThan(56));
  });

  testWidgets('a keyboard on its way builds no row again', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    var built = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudyScreen(
          body: (context, padding) => ListView(
            padding: padding,
            children: [
              Builder(
                builder: (context) {
                  built++;
                  return const SizedBox(height: 40);
                },
              ),
            ],
          ),
          foot: const SizedBox(key: _foot, height: 52),
        ),
      ),
    );
    built = 0;
    for (var up = 20.0; up <= 300; up += 20) {
      tester.view.viewInsets = FakeViewPadding(bottom: up);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getRect(find.byKey(_foot)).bottom, 852 - 300 - 8);
    expect(built, 0);
  });

  testWidgets('a body that is a method of its state follows that state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildCloudyTheme(), home: const _Counter()),
    );
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.byKey(_head));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  Widget _body(BuildContext context, EdgeInsets padding) => Text('$_count');

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: GestureDetector(
      key: _head,
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _count++),
      child: const SizedBox(height: 40),
    ),
    body: _body,
  );
}
