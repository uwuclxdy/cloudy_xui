// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyEmptyState pins: the 32px text4 sprite glyph, the 16px 500 text
// title, the 14px text3 lede, the 48/24 padding and the action spacing.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the glyph is 32px in text4', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyEmptyState(
          title: 'No deploys yet',
          icon: CloudyIcons.folder,
        ),
      ),
    );
    expect(
      tester.widget<CloudyIcon>(find.byType(CloudyIcon)).icon,
      CloudyIcons.folder,
    );
    expect(tester.getSize(find.byType(CloudyIcon)), const Size(32, 32));
    final theme = tester.widget<IconTheme>(
      find.descendant(
        of: find.byType(CloudyEmptyState),
        matching: find.byType(IconTheme),
      ),
    );
    expect(theme.data.color, cloudyMocha.text4);
    expect(theme.data.size, 32);
  });

  testWidgets('the title is 16px 500 text and the lede 14px text3', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyEmptyState(
          title: 'No deploys yet',
          lede: 'Push a branch to see one here.',
        ),
      ),
    );
    final title = tester.widget<Text>(find.text('No deploys yet'));
    expect(title.style!.fontSize, CloudyType.md.fontSize);
    expect(title.style!.fontWeight, CloudyType.w500);
    expect(title.style!.color, cloudyMocha.text);
    final lede = tester.widget<Text>(
      find.text('Push a branch to see one here.'),
    );
    expect(lede.style!.fontSize, CloudyType.base.fontSize);
    expect(lede.style!.color, cloudyMocha.text3);
  });

  testWidgets('the panel pads 48/24 and the action follows', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudyEmptyState(
          title: 'No deploys yet',
          lede: 'Push a branch to see one here.',
          action: CloudyButton(label: 'Deploy now', onPressed: () {}),
        ),
      ),
    );
    final panel = tester.widget<Padding>(
      find
          .ancestor(
            of: find.text('No deploys yet'),
            matching: find.byType(Padding),
          )
          .first,
    );
    expect(
      panel.padding,
      const EdgeInsets.symmetric(
        horizontal: CloudySpace.s6,
        vertical: CloudySpace.s12,
      ),
    );
    expect(find.byType(CloudyButton), findsOneWidget);
  });
}
