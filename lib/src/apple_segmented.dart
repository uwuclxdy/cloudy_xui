// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The segmented control on iOS 26+: Apple's UISegmentedControl
// (native_control.dart), and over each of its segments the focus, the keys and
// the screen-reader node a drawn one has. Internal.
import 'package:cloudy_xui/src/glass.dart' show cloudyRunAppCallback;
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Apple's control takes its own touches; each segment keeps the drawn one's
/// focus and keys, its ring and its screen-reader node over the segment's share
/// of the control (Apple's segments split its width equally). The keys span
/// Apple's control whatever width the parent gives, and the control sits at the
/// start and runs from it, as the drawn segments do: native lays Apple's
/// segments out in the direction sent.
class CloudyAppleSegmented extends StatelessWidget {
  /// Constructs the native control.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAppleSegmented({
    required this.segments,
    required this.selectedIndex,
    required this.focusNodes,
    required this.autofocus,
    required this.enabled,
    required this.onSelected,
    super.key,
  });

  /// The titles.
  final List<String> segments;

  /// The picked one.
  final int selectedIndex;

  /// One for each segment.
  final List<FocusNode> focusNodes;

  /// Whether the picked one takes focus on mount.
  final bool autofocus;

  /// Whether it looks and reads enabled.
  final bool enabled;

  /// The pick a touch, a key or a screen reader makes; null refuses them.
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final onSelected = this.onSelected;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: Stack(
        children: [
          CloudyNativeControl<int>(
            kind: CloudyNativeSegmented(
              segments: segments,
              value: selectedIndex,
              enabled: enabled,
              rtl: Directionality.of(context) == TextDirection.rtl,
            ),
            // Apple's control plays no haptic of its own on a pick: a tap on
            // a segment or a thumb drag across segments on the iOS 27
            // simulator reached no UIKit feedback generator, so the drawn
            // path's tick plays.
            onChanged: onSelected,
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (var i = 0; i < segments.length; i++)
                  Expanded(
                    child: _SegmentKeys(
                      label: segments[i],
                      selected: i == selectedIndex,
                      focusNode: focusNodes[i],
                      autofocus: autofocus && i == selectedIndex,
                      enabled: enabled,
                      // The pick a touch on Apple's segment reports.
                      onPressed: onSelected == null
                          ? null
                          : () => onSelected(i),
                      ring: p.focusRing,
                      // Apple's thumb keeps its own edge.
                      keyline: i == selectedIndex ? null : p.bg,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One native segment's focus and screen-reader node: Enter or Space picks
/// it, as on the drawn segment's press, a screen reader's tap as a touch on
/// Apple's segment does, and keyboard focus rings its share of Apple's
/// control. As on the drawn path, only the selected segment's node is a Tab
/// stop, and the arrows, Home and End are handled above every segment.
class _SegmentKeys extends StatefulWidget {
  /// Constructs one segment's keys.
  // ignore: unnecessary_type_name_in_constructor
  const _SegmentKeys({
    required this.label,
    required this.selected,
    required this.focusNode,
    required this.autofocus,
    required this.enabled,
    required this.onPressed,
    required this.ring,
    required this.keyline,
  });

  final String label;
  final bool selected;
  final FocusNode focusNode;
  final bool autofocus;
  final bool enabled;
  final VoidCallback? onPressed;
  final Color ring;
  final Color? keyline;

  @override
  State<_SegmentKeys> createState() => _SegmentKeysState();
}

class _SegmentKeysState extends State<_SegmentKeys> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(
        event,
        takes: widget.enabled,
      ).apply(event, widget.onPressed);

  // A screen reader's tap picks as a touch on Apple's segment does: the
  // picked one reports no change, and a throw is reported naming the
  // control.
  void _onTap() {
    if (widget.selected) return;
    cloudyRunAppCallback(
      "while handling a screen reader's action on the native segmented",
      widget.onPressed!,
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: widget.label,
    // A control from its first frame, as the drawn segment's press is.
    enabled: widget.enabled,
    selected: widget.selected,
    inMutuallyExclusiveGroup: true,
    onTap: widget.onPressed == null ? null : _onTap,
    child: Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.enabled,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: _onKeyEvent,
      child: cloudyFocusRing(
        focused:
            widget.focusNode.hasFocus &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional,
        color: widget.ring,
        radius: CloudyRadii.pill,
        keyline: widget.keyline,
        child: const SizedBox.expand(),
      ),
    ),
  );
}
