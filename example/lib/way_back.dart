// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The way back on a page that can be the first one of an app.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

/// What the arrow in the head of a page does; null on the first page of an
/// app, which has none.
VoidCallback? wayBack(BuildContext context) =>
    Navigator.canPop(context) ? () => Navigator.maybePop(context) : null;

/// The head [child] of a page, with an arrow before it where the page was
/// opened from another one.
class WayBack extends StatelessWidget {
  /// Puts the arrow before [child].
  const WayBack({required this.child, super.key});

  /// The page's head.
  final Widget child;

  @override
  Widget build(BuildContext context) => !Navigator.canPop(context)
      ? child
      : Row(
          children: [
            CloudyButton(
              icon: CloudyIcons.arrowLeft,
              semanticLabel: 'Back',
              variant: CloudyButtonVariant.secondary,
              size: CloudyButtonSize.lg,
              onPressed: () => Navigator.maybePop(context),
            ),
            Expanded(child: child),
          ],
        );
}
