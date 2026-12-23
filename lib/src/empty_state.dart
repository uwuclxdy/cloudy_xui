// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyEmptyState: the empty state (components.css "---- Empty state ----").
// A centred column: a 32px decorative sprite glyph, a title, one lede line, at
// most one action. The icon-to-title step is the web's gap plus the icon's own
// margin (16px); the action sits 20px under the lede.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One widget for the empty state.
///
/// ```dart
/// CloudyEmptyState(
///   icon: CloudyIcons.folder,
///   title: 'No deploys yet',
///   lede: 'Push a branch to see one here.',
///   action: CloudyButton(label: 'Deploy now', onPressed: deploy),
/// )
/// ```
class CloudyEmptyState extends StatelessWidget {
  /// Constructs a [CloudyEmptyState].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyEmptyState({
    required this.title,
    super.key,
    this.icon,
    this.lede,
    this.action,
  });

  /// The title line.
  final String title;

  /// The 32px decorative glyph, in text4.
  final CloudyIcons? icon;

  /// One line of lede under the title.
  final String? lede;

  /// At most one action.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.s6,
        vertical: CloudySpace.s12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            IconTheme(
              data: IconThemeData(color: p.text4, size: 32),
              child: CloudyIcon(icon!),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: CloudyType.md.copyWith(
              fontWeight: CloudyType.w500,
              height: 1.3,
              color: p.text,
            ),
          ),
          if (lede != null) ...[
            const SizedBox(height: CloudySpace.s2),
            Text(
              lede!,
              textAlign: TextAlign.center,
              style: CloudyType.base.copyWith(color: p.text3),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}
