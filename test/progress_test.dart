// CloudyProgress pins: the 3px surface2 pill track, the accent fill at the
// value fraction, and the label + value semantics.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the track is 3px tall on surface2 with pill corners', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyProgress(value: 0.64)));
    final track = tester.getSize(
      find.byKey(const ValueKey('cloudyProgressTrack')),
    );
    expect(track.height, 3);
    final colored = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(const ValueKey('cloudyProgressTrack')),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(colored.color, cloudyMocha.surface2);
  });

  testWidgets('the fill is accent at the value fraction of the track', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyProgress(value: 0.64)));
    await tester.pumpAndSettle();
    final trackWidth = tester
        .getSize(find.byKey(const ValueKey('cloudyProgressTrack')))
        .width;
    final fillWidth = tester
        .getSize(find.byKey(const ValueKey('cloudyProgressFill')))
        .width;
    expect(fillWidth, closeTo(trackWidth * 0.64, 0.5));
    final fill = tester.widget<SizedBox>(
      find.byKey(const ValueKey('cloudyProgressFill')),
    );
    final deco = (fill.child! as DecoratedBox).decoration as BoxDecoration;
    expect(deco.color, cloudyMocha.accent);
  });

  testWidgets('the progress announces its label and value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyProgress(value: 0.64, semanticLabel: 'Uploading')),
    );
    final data = tester.getSemantics(find.byType(CloudyProgress));
    expect(data.label, 'Uploading');
    expect(data.value, '64%');
    handle.dispose();
  });
}
