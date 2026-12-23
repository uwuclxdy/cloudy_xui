// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAvatar pins: the accent-quiet fill + accent-line edge + accent-text
// initials, the size ladder (24/32/40/48 and 10/12/14/16px), the neutral mono
// "more" chip, the presence dot colours, and the accessible name.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the initials disc is accent-quiet with an accent-line edge', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyAvatar(label: 'RO')));
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyAvatarBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.accentQuiet);
    expect((deco.border! as Border).top.color, cloudyMocha.accentLine);
    final text = tester.widget<Text>(find.text('RO'));
    expect(text.style!.color, cloudyMocha.accentText);
    expect(text.style!.fontWeight, CloudyType.w600);
    expect(text.style!.fontFamily, CloudyType.sansFamily);
  });

  // `[data-theme="light"] .avatar` takes the shared accent-label remix, which
  // Chrome paints 0xFF006392. --accent-text alone reads 4.35:1 on the quiet
  // fill.
  testWidgets('light initials take the accent-label remix', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(brightness: Brightness.light),
        home: const Center(child: CloudyAvatar(label: 'RO')),
      ),
    );
    final color = tester.widget<Text>(find.text('RO')).style!.color!;
    const web = Color(0xFF006392);
    expect((color.r - web.r).abs() * 255, lessThanOrEqualTo(1.01));
    expect((color.g - web.g).abs() * 255, lessThanOrEqualTo(1.01));
    expect((color.b - web.b).abs() * 255, lessThanOrEqualTo(1.01));
  });

  testWidgets('the size ladder is 24/32/40/48 with 10/12/14/16px initials', (
    tester,
  ) async {
    final cases = <(CloudyAvatarSize, double, double)>[
      (CloudyAvatarSize.sm, CloudySpace.s6, 10),
      (CloudyAvatarSize.md, CloudySpace.s8, CloudyType.sm.fontSize!),
      (CloudyAvatarSize.lg, CloudySpace.s10, CloudyType.base.fontSize!),
      (CloudyAvatarSize.xl, CloudySpace.s12, CloudyType.md.fontSize!),
    ];
    for (final (size, disc, font) in cases) {
      await tester.pumpWidget(_app(CloudyAvatar(label: 'RO', size: size)));
      final body = tester.getSize(
        find.byKey(const ValueKey('cloudyAvatarBody')),
      );
      expect(body.width, disc, reason: size.name);
      expect(body.height, disc, reason: size.name);
      expect(
        tester.widget<Text>(find.text('RO')).style!.fontSize,
        font,
        reason: size.name,
      );
    }
  });

  testWidgets('the more chip is mono on the neutral fill', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyAvatar(label: '+12', variant: CloudyAvatarVariant.more)),
    );
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyAvatarBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.surface2);
    expect((deco.border! as Border).top.color, cloudyMocha.line);
    final text = tester.widget<Text>(find.text('+12'));
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.color, cloudyMocha.text3);
  });

  testWidgets('the presence dot takes the semantic colour', (tester) async {
    final cases = <(CloudyAvatarPresence, Color)>[
      (CloudyAvatarPresence.online, cloudyMocha.success),
      (CloudyAvatarPresence.away, cloudyMocha.warning),
      (CloudyAvatarPresence.busy, cloudyMocha.danger),
      (CloudyAvatarPresence.offline, cloudyMocha.text4),
    ];
    for (final (presence, color) in cases) {
      await tester.pumpWidget(
        _app(CloudyAvatar(label: 'RO', presence: presence)),
      );
      final dot = tester.widget<Container>(
        find.byKey(const ValueKey('cloudyAvatarPresence')),
      );
      final deco = dot.decoration! as BoxDecoration;
      expect(deco.color, color, reason: presence.name);
    }
  });

  testWidgets('the presence dot is 30 percent of the padding box', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyAvatar(label: 'RO', presence: CloudyAvatarPresence.online),
      ),
    );
    final dotSize = tester.getSize(
      find.byKey(const ValueKey('cloudyAvatarPresence')),
    );
    expect(dotSize.width, (CloudySpace.s8 - 2) * 0.3);
    expect(dotSize.height, (CloudySpace.s8 - 2) * 0.3);
  });

  testWidgets('the avatar announces its accessible name', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyAvatar(label: 'RO', semanticLabel: 'Riva Okonkwo')),
    );
    final data = tester.getSemantics(find.byType(CloudyAvatar));
    expect(data.label, 'Riva Okonkwo');
    handle.dispose();
  });
}
