// CloudyCallout: the callout family (components.css "---- Callout / alert ----").
// A 6 percent tint of the semantic colour over surface1, the lit top edge, and
// the variant's sprite glyph in the semantic colour. The icon centres on the
// body (cloudy's 2026-09-02 call), so a two-line body keeps its icon on the
// panel's centre.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// The semantic tone. [info] folds into the accent (the web's `--info` is
/// `var(--accent)`); the others are the status colours.
enum CloudyCalloutVariant {
  /// `.callout-info`: the accent, `i-info`.
  info,

  /// `.callout-success`, `i-success`.
  success,

  /// `.callout-warning`, `i-warning`.
  warning,

  /// `.callout-danger`, `i-error`.
  danger,
}

/// One widget for the callout family.
///
/// ```dart
/// CloudyCallout(
///   title: 'Heads up',
///   body: 'Your free trial ends in 3 days.',
///   variant: CloudyCalloutVariant.info,
/// )
/// ```
class CloudyCallout extends StatelessWidget {
  /// Constructs a [CloudyCallout].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCallout({
    required this.title,
    required this.body,
    super.key,
    this.variant = CloudyCalloutVariant.info,
  });

  /// The title line.
  final String title;

  /// The body line, wraps anywhere.
  final String body;

  /// Which semantic tint, icon colour and status glyph this is.
  final CloudyCalloutVariant variant;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final (status, glyph) = switch (variant) {
      CloudyCalloutVariant.info => (p.accent, CloudyIcons.info),
      CloudyCalloutVariant.success => (p.success, CloudyIcons.success),
      CloudyCalloutVariant.warning => (p.warning, CloudyIcons.warning),
      CloudyCalloutVariant.danger => (p.danger, CloudyIcons.error),
    };
    return Container(
      key: const ValueKey('cloudyCalloutBody'),
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.s4,
        vertical: 12,
      ),
      decoration: CloudyLitEdgeDecoration(
        color: CloudyMix.tint(status, 0.06, p.surface1, p),
        borderRadius: CloudyRadii.allR2,
        border: p.litEdge,
      ),
      child: Row(
        children: [
          IconTheme(
            data: IconThemeData(color: status, size: 16),
            child: CloudyIcon(glyph),
          ),
          const SizedBox(width: CloudySpace.s3),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: CloudyType.base.copyWith(
                    fontWeight: CloudyType.w500,
                    height: 1.3,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  key: const ValueKey('cloudyCalloutBodyText'),
                  style: CloudyType.sm.copyWith(color: p.text2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
