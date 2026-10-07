// CloudyCodeBlock: the code block (components.css "---- Code / kbd ----" and
// the copy affordance). A label strip (file name, language pinned right) over
// a pre on the well, with a bare 24px copy button floating at the code's
// top-right corner. The button is hidden until the block is hovered or focused
// (always visible on touch), copies through the onCopy callback, swaps to a
// check that pops in and holds 1200ms, and is keyboard-operable.
import 'dart:async';

import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the code block. The copy affordance stays hidden until the
/// block is hovered or keyboard focus reaches it (always visible on a touch
/// platform), and [onCopy] is the consumer's clipboard hook: the block only
/// owns the check swap.
///
/// ```dart
/// CloudyCodeBlock(
///   code: 'cargo build --release',
///   fileName: 'deploy.sh',
///   language: 'bash',
///   onCopy: copyToClipboard,
/// )
/// ```
class CloudyCodeBlock extends StatefulWidget {
  /// Constructs a [CloudyCodeBlock].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCodeBlock({
    required this.code,
    super.key,
    this.fileName,
    this.language,
    this.onCopy,
  });

  /// The code text.
  final String code;

  /// The file name on the label strip's left.
  final String? fileName;

  /// The language (or exit status) pinned to the strip's right.
  final String? language;

  /// The clipboard write; the block shows the check after it fires.
  final VoidCallback? onCopy;

  @override
  State<CloudyCodeBlock> createState() => _CloudyCodeBlockState();
}

class _CloudyCodeBlockState extends State<CloudyCodeBlock> {
  bool _hovered = false;
  bool _copyHovered = false;
  bool _copied = false;
  late final FocusNode _copyFocus = FocusNode();

  bool get _hasHead => widget.fileName != null || widget.language != null;

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  void initState() {
    super.initState();
    _copyFocus.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void dispose() {
    _copyFocus.removeListener(_handleFocusChange);
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    _copyFocus.dispose();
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

  void _setCopyHovered(bool value) {
    if (_copyHovered != value) setState(() => _copyHovered = value);
  }

  // ui.js `initCodeCopy` holds the check 1200ms and announces "Copied" for the
  // hold; the block mirrors that instead of a bare 180ms swap.
  Future<void> _copy() async {
    widget.onCopy?.call();
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (mounted) setState(() => _copied = false);
  }

  // The copy button's own keyboard activation (the package's CloudyPress
  // key handling): Enter or Space copies.
  KeyEventResult _onCopyKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      unawaited(_copy());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final stripStyle = CloudyType.kbd.copyWith(
      fontWeight: CloudyType.w500,
      height: 1,
      color: p.text4,
    );
    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_hasHead)
            Container(
              key: const ValueKey('cloudyCodeHead'),
              padding: const EdgeInsets.symmetric(
                horizontal: CloudySpace.s4,
                vertical: CloudySpace.s2,
              ),
              decoration: BoxDecoration(
                color: p.well,
                border: Border(
                  top: BorderSide(color: p.lineSoft),
                  left: BorderSide(color: p.lineSoft),
                  right: BorderSide(color: p.lineSoft),
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(CloudyRadii.r1),
                ),
              ),
              // The web's `.code-head > :last-child { margin-left: auto }`
              // pins the last slot (the language, or a lone file name) right.
              child: Row(
                children: [
                  if (widget.fileName != null && widget.language != null)
                    Text(widget.fileName!, style: stripStyle),
                  const Spacer(),
                  if (widget.language != null)
                    Text(widget.language!, style: stripStyle)
                  else if (widget.fileName != null)
                    Text(widget.fileName!, style: stripStyle),
                ],
              ),
            ),
          Stack(
            children: [
              Container(
                key: const ValueKey('cloudyCodePre'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: CloudySpace.s4,
                  vertical: CloudySpace.s3,
                ),
                decoration: BoxDecoration(
                  color: p.well,
                  border: Border.all(color: p.lineSoft),
                  borderRadius: _hasHead
                      ? const BorderRadius.vertical(
                          bottom: Radius.circular(CloudyRadii.r1),
                        )
                      : BorderRadius.circular(CloudyRadii.r1),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectionArea(
                    child: Text(
                      widget.code,
                      style: CloudyType.data.copyWith(
                        height: 1.5,
                        color: p.text2,
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.onCopy != null)
                Positioned(
                  top: CloudySpace.s2,
                  right: CloudySpace.s2,
                  child: _copyButton(p),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _copyButton(CloudyPalette p) {
    final visible =
        _hovered || _copied || _copyFocus.hasFocus || _coarse(context);
    // The web's `.code-copy:focus-visible` paints the text colour and the
    // surface-2 80% fill, the same costume as its `:hover`.
    final copyFocused =
        _copyFocus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final emphasized = _copyHovered || copyFocused;
    final color = emphasized ? p.text : p.text3;
    final fill = emphasized
        ? p.surface2.withValues(alpha: 0.8)
        : const Color(0x00000000);
    final size = _coarse(context) ? 44.0 : 24.0;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Opacity(
      opacity: visible ? 1 : 0,
      child: Focus(
        focusNode: _copyFocus,
        onKeyEvent: _onCopyKey,
        child: Semantics(
          button: true,
          label: _copied ? 'Copied' : 'Copy code',
          onTap: widget.onCopy == null ? null : _copy,
          child: MouseRegion(
            onEnter: (_) => _setCopyHovered(true),
            onExit: (_) => _setCopyHovered(false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _copy,
              child: Container(
                key: const ValueKey('cloudyCodeCopy'),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(CloudyRadii.pill),
                ),
                child: Center(
                  child: SizedBox(
                    width: 14,
                    height: 14,
                    child: _copied
                        ? TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: reduce ? 1 : 0.6,
                              end: 1,
                            ),
                            duration: reduce
                                ? Duration.zero
                                : CloudyMotion.near,
                            curve: reduce
                                ? Curves.linear
                                : CloudyMotion.easeOut,
                            builder: (context, scale, child) =>
                                Transform.scale(scale: scale, child: child),
                            child: CustomPaint(painter: _CheckGlyph(color)),
                          )
                        : CustomPaint(painter: _CopyGlyph(color)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The copy glyph: two overlapping rounded rects, in the button's colour.
class _CopyGlyph extends CustomPainter {
  /// Constructs the copy glyph with its [color].
  // ignore: unnecessary_type_name_in_constructor
  const _CopyGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final back = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.4,
        size.height * 0.1,
        size.width * 0.5,
        size.height * 0.5,
      ),
      const Radius.circular(2),
    );
    final front = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.1,
        size.height * 0.4,
        size.width * 0.5,
        size.height * 0.5,
      ),
      const Radius.circular(2),
    );
    canvas
      ..drawRRect(back, paint)
      ..drawRRect(front, paint);
  }

  @override
  bool shouldRepaint(covariant _CopyGlyph oldDelegate) =>
      oldDelegate.color != color;
}

/// The check glyph, in the button's colour.
class _CheckGlyph extends CustomPainter {
  /// Constructs the check glyph with its [color].
  // ignore: unnecessary_type_name_in_constructor
  const _CheckGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.55)
      ..lineTo(size.width * 0.42, size.height * 0.75)
      ..lineTo(size.width * 0.8, size.height * 0.3);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckGlyph oldDelegate) =>
      oldDelegate.color != color;
}
