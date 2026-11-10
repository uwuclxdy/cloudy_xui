// CloudyCard: the card family (components.css "---- Card ----"). One opaque
// surface-1 box with the drawn card line (--card-line), r2 corners and the
// web's default 20px padding. A static card never moves; an interactive card
// (onTap set) is the whole surface as a button: a mouse shows the click hand,
// a fine pointer's hover lifts it 2px (on Android on the fast spring; not under
// reduced motion), its focus ring with it, and swaps the line for the
// contact-2 coats (p.elev2), Enter or Space
// activate it, and focus draws a 2px accent outline. No border, no lit edge,
// no shadow at rest beyond the drawn line.
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the card family. A static card takes no [onTap]; an
/// interactive card is the whole surface as a button:
///
/// ```dart
/// CloudyCard(
///   onTap: open,
///   semanticLabel: 'Open deployment',
///   child: const Text('Deployment #1284'),
/// )
/// ```
class CloudyCard extends StatefulWidget {
  /// Constructs a [CloudyCard].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCard({
    super.key,
    this.child,
    this.onTap,
    this.semanticLabel,
    this.padding = const EdgeInsets.all(CloudySpace.s5),
    this.focusNode,
    this.autofocus = false,
  });

  /// The card's content. Null paints an empty surface.
  final Widget? child;

  /// Invoked on a tap release, Enter, or Space. Null selects the static form:
  /// no hover lift, no button role, no keyboard activation.
  final VoidCallback? onTap;

  /// The semantics label. Defaults to the child's own text when null.
  final String? semanticLabel;

  /// The card's inner padding. The web default is 20px (`--space-5`).
  final EdgeInsetsGeometry padding;

  /// The focus node the interactive card wires keyboard activation onto. One
  /// is created and disposed when null.
  final FocusNode? focusNode;

  /// Whether the interactive card requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyCard> createState() => _CloudyCardState();
}

class _CloudyCardState extends State<CloudyCard> {
  late FocusNode _focusNode;
  bool _hovered = false;

  bool get _interactive => widget.onTap != null;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void didUpdateWidget(covariant CloudyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!_interactive || event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      widget.onTap?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // The web's `.card-interactive:hover` replaces the drawn line with the
  // `--contact-2` coats (tokens.dart's elev2, same three hue-280 shadows).
  List<BoxShadow> _shadows(CloudyPalette p, bool hovered) {
    return hovered ? p.elev2 : <BoxShadow>[p.cardLine];
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final reduce = cloudyReduceMotion(context);
    final hovered = _interactive && _hovered;
    final focused =
        _interactive &&
        _focusNode.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

    final lift = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.tint,
      CloudyMotion.standard,
    );
    // Reduced motion keeps the coats' `box-shadow` transition: the web's
    // reduced block drops only the lift.
    final box = AnimatedContainerPreserved(
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      decoration: BoxDecoration(
        color: p.surface1,
        borderRadius: CloudyRadii.allR2,
        boxShadow: _shadows(p, hovered),
      ),
      padding: widget.padding,
      child: switch (widget.child) {
        final child? => CloudyOpaqueGround(
          kind: CloudyGroundKind.card,
          child: child,
        ),
        null => null,
      },
    );
    // The ring rides inside the lift: the web's outline moves with the
    // card's `translateY(-2px)`.
    final card = TweenAnimationBuilderPreserved<double>(
      // Reduced motion keeps the coats and drops the lift, as the web's
      // `.card-interactive:hover { transform: none }` does.
      tween: Tween(end: hovered && !reduce ? -2 : 0),
      duration: reduce ? Duration.zero : lift.duration,
      curve: reduce ? Curves.linear : lift.move,
      builder: (context, dy, child) =>
          Transform.translate(offset: Offset(0, dy), child: child),
      child: _interactive
          // No keyline: `.card`'s own `box-shadow` (the drawn line, the
          // hover's contact coats) outranks the base `:focus-visible` one,
          // equal specificity with components.css after tokens.css.
          ? cloudyFocusRing(
              focused: focused,
              accent: p.accent,
              radius: CloudyRadii.r2,
              child: box,
            )
          : box,
    );

    if (!_interactive) return card;

    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: true,
      onKeyEvent: _onKeyEvent,
      child: Semantics(
        button: true,
        enabled: true,
        label: widget.semanticLabel,
        onTap: widget.onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: card,
          ),
        ),
      ),
    );
  }
}
