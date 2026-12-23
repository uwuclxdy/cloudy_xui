// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's foundations page, on the sky light: the brand mark, the
// palette as tappable swatches that copy their value, the type ladder, the
// tag and icon tile tones, and the whole icon set.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/copy_confirmation.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The foundations page.
class FoundationsPage extends StatelessWidget {
  /// Constructs the page.
  const FoundationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final swatches = [
      ('bg', p.bg),
      ('surface1', p.surface1),
      ('surface2', p.surface2),
      ('surface3', p.surface3),
      ('line', p.line),
      ('text', p.text),
      ('text2', p.text2),
      ('text3', p.text3),
      ('accent', p.accent),
      ('accent2', p.accent2),
      ('success', p.success),
      ('warning', p.warning),
      ('danger', p.danger),
    ];
    final ladder = [
      ('x3l', CloudyType.x3l),
      ('x2l', CloudyType.x2l),
      ('xl', CloudyType.xl),
      ('lg', CloudyType.lg),
      ('md', CloudyType.md),
      ('base', CloudyType.base),
      ('sm', CloudyType.sm),
      ('xs', CloudyType.xs),
      ('code', CloudyType.code),
    ];
    return GalleryPage(
      title: 'Foundations',
      subtitle: 'Acme',
      sky: true,
      children: [
        Row(
          spacing: CloudySpace.s4,
          children: [
            const CloudySona(size: CloudySpace.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s1,
                children: [
                  Text(
                    'Acme',
                    style: CloudyType.xl.copyWith(
                      fontWeight: CloudyType.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    'One identity on every platform: hue-268 neutrals, '
                    'sapphire, Onest and JetBrains Mono.',
                    style: CloudyType.sm.copyWith(color: p.text2),
                  ),
                ],
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'Colour',
          lede: 'Tap a swatch to copy its value.',
          children: [
            Wrap(
              spacing: CloudySpace.s4,
              runSpacing: CloudySpace.s4,
              children: [
                for (final (name, color) in swatches)
                  CloudySwatch(
                    color: color,
                    label: name,
                    semanticLabel: 'Copy $name',
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: _hex(color)));
                      if (!context.mounted) return;
                      // Android 13 and later show their own confirmation.
                      if (await platformConfirmsCopy()) return;
                      if (!context.mounted) return;
                      CloudyToast.show(
                        context,
                        title: 'Copied $name',
                        message: '${_hex(color)} is on the clipboard.',
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Type',
          children: [
            for (final (name, style) in ladder)
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: CloudySpace.s3,
                children: [
                  SizedBox(
                    width: CloudySpace.s12,
                    child: Text(
                      name,
                      style: CloudyType.code.copyWith(color: p.text3),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Ship the build before lunch',
                      style: style.copyWith(color: p.text),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
          ],
        ),
        GallerySection(
          title: 'Tones',
          children: [
            Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s2,
              children: [
                for (final variant in CloudyTagVariant.values)
                  CloudyTag(variant.name, variant: variant, dot: true),
              ],
            ),
            Wrap(
              spacing: CloudySpace.s3,
              runSpacing: CloudySpace.s3,
              children: [
                for (final (icon, variant) in const [
                  (CloudyIcons.upload, CloudyIconTileVariant.accent),
                  (CloudyIcons.chart, CloudyIconTileVariant.accent2),
                  (CloudyIcons.success, CloudyIconTileVariant.success),
                  (CloudyIcons.warning, CloudyIconTileVariant.warning),
                  (CloudyIcons.error, CloudyIconTileVariant.danger),
                ])
                  CloudyIconTile(icon, variant: variant),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Icons',
          lede: '${CloudyIcons.values.length} glyphs, drawn from the web set.',
          children: [
            Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s4,
              children: [
                for (final icon in CloudyIcons.values)
                  SizedBox(
                    width: CloudySpace.s20,
                    child: Column(
                      spacing: CloudySpace.s1,
                      children: [
                        CloudyIcon(icon, size: CloudyIconSize.lg),
                        Text(
                          icon.name,
                          style: CloudyType.xs.copyWith(color: p.text3),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// [color] as `#rrggbb`.
String _hex(Color color) {
  String channel(double v) =>
      (v * 255).round().toRadixString(16).padLeft(2, '0');
  return '#${channel(color.r)}${channel(color.g)}${channel(color.b)}';
}
