// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDisclosure: the disclosure (components.css "---- Disclosure (native
// details/summary) ----", references/components.md "Disclosure"). A summary
// row (8px padding, r1, 500 14/1.2 in text-2, text once open) leads with the
// 14px `i-chevron-right`, which turns a quarter on open over --dur-tint;
// under the pointer the row takes the system's neutral hover, surface-2 under
// text, and like the web it declares no fade for it. The body lines up with
// the label (8 / 8 / 12 / 30), or with the disclosure's own edges when
// `flush` drops its left and right insets (8 / 0 / 12 / 0); it shows and
// hides at once, because a bare `.disclosure` is native `details` and the
// animated fold is the `.accordion`'s. Like `details`, a shut body keeps its
// state. Open by default, as the web says to author it. Focus rings the row
// 2px inside its own corners with no keyline (`.disclosure
// summary:focus-visible`); the coarse block floors the row at 44. Reduced
// motion snaps the turn.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A disclosure summary's fill and label: `.disclosure summary` text-2,
/// `.disclosure[open] > summary` text, and the shared neutral hover
/// (`.disclosure summary:hover`) surface-2 under text, open or shut.
({Color fill, Color label}) cloudyDisclosureSummaryColors(
  CloudyPalette p, {
  required bool open,
  required bool hovered,
}) {
  if (hovered) return (fill: p.surface2, label: p.text);
  return (fill: const Color(0x00000000), label: open ? p.text : p.text2);
}

/// One widget for the disclosure: a summary row that opens and shuts its
/// body. It keeps its own open state, as native `details` does.
///
/// ```dart
/// CloudyDisclosure(
///   title: 'Edge regions',
///   child: Text('eu-west-2, us-east-1, ap-south-1'),
/// )
/// ```
class CloudyDisclosure extends StatefulWidget {
  /// Constructs a [CloudyDisclosure].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyDisclosure({
    required this.title,
    required this.child,
    super.key,
    this.initiallyOpen = true,
    this.flush = false,
    this.autofocus = false,
  });

  /// The summary row's label, sentence case.
  final String title;

  /// The body, set in the page's body text.
  final Widget child;

  /// Whether the disclosure starts open. The web authors it open: collapse
  /// is the reader's choice, and a reader who never expands it still gets
  /// the content.
  final bool initiallyOpen;

  /// Whether the body drops its left and right insets, so its content runs
  /// flush with the disclosure's own edges. The 8 above and the 12 below
  /// stay.
  final bool flush;

  /// Whether the summary requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyDisclosure> createState() => _CloudyDisclosureState();
}

class _CloudyDisclosureState extends State<CloudyDisclosure> {
  // `.disclosure summary { padding: var(--space-2); gap: var(--space-2) }`,
  // the 14px glyph, and the body's `padding: 8 8 12 calc(8 * 2 + 14)`.
  static const double _pad = CloudySpace.s2;
  static const double _glyph = 14;
  static const EdgeInsets _bodyPad = EdgeInsets.fromLTRB(
    _pad * 2 + _glyph,
    CloudySpace.s2,
    CloudySpace.s2,
    CloudySpace.s3,
  );
  static const EdgeInsets _bodyPadFlush = EdgeInsets.fromLTRB(
    0,
    CloudySpace.s2,
    0,
    CloudySpace.s3,
  );

  // `500 var(--t-3)/1.2 var(--font-sans)`.
  static final TextStyle _labelStyle = CloudyType.base.copyWith(
    fontWeight: CloudyType.w500,
    height: 1.2,
  );

  late bool _open = widget.initiallyOpen;
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = _coarse(context);
    final reduce = cloudyReduceMotion(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudyPress(
          onPressed: () => setState(() => _open = !_open),
          focusNode: _focusNode,
          autofocus: widget.autofocus,
          // No jelly press: the web's press block names `.btn` and `.tab-box`.
          squash: false,
          expanded: _open,
          semanticLabel: widget.title,
          builder:
              (
                context, {
                required hovered,
                required pressed,
                required focused,
              }) {
                final colors = cloudyDisclosureSummaryColors(
                  p,
                  open: _open,
                  hovered: hovered,
                );
                return cloudyFocusRing(
                  focused: focused,
                  accent: p.accent,
                  radius: CloudyRadii.r1,
                  // `.disclosure summary:focus-visible { outline-offset:
                  // -2px; box-shadow: none }`: inside the row, no keyline.
                  offset: -2,
                  child: Container(
                    key: const ValueKey('cloudyDisclosureSummary'),
                    constraints: BoxConstraints(
                      minHeight: coarse ? CloudyControls.minTarget : 0,
                    ),
                    padding: const EdgeInsets.all(_pad),
                    decoration: BoxDecoration(
                      color: colors.fill,
                      borderRadius: CloudyRadii.all,
                    ),
                    child: Row(
                      spacing: _pad,
                      children: [
                        IconTheme(
                          data: IconThemeData(
                            color: colors.label,
                            size: _glyph,
                          ),
                          child: AnimatedRotationPreserved(
                            turns: _open ? 0.25 : 0,
                            duration: reduce
                                ? Duration.zero
                                : CloudyMotion.tint,
                            curve: CloudyMotion.standard,
                            child: const CloudyIcon(CloudyIcons.chevronRight),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            widget.title,
                            style: _labelStyle.copyWith(color: colors.label),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
        ),
        // A shut body stays mounted, as native `details` keeps it in the
        // DOM: its state survives, while it takes no room, paint, hit,
        // focus, semantics or ticker (it is still laid out).
        Visibility(
          visible: _open,
          maintainState: true,
          child: Padding(
            padding: widget.flush ? _bodyPadFlush : _bodyPad,
            child: DefaultTextStyle(
              style: CloudyType.base.copyWith(color: p.text),
              child: widget.child,
            ),
          ),
        ),
      ],
    );
  }
}
