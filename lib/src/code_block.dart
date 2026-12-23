// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeBlock: the code block (components.css "---- Code / kbd ----" and
// the copy affordance). A label strip (file name, language pinned right) over
// a pre on the well, with a bare 24px copy button floating at the code's
// top-right corner. The pre wears the scroll-edge fade. The button is hidden
// until the block is hovered or keyboard or screen-reader focus reaches it
// (always visible on touch), reads to a screen reader right before the code
// even while hidden, copies through the onCopy callback, swaps the sprite's
// copy glyph for its check, or for its error glyph in danger when the write
// fails, which pops in and holds 1200ms, and is keyboard-operable.
import 'dart:async';

import 'package:cloudy_xui/src/code_head.dart';
import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:material_ui/material_ui.dart';

/// One widget for the code block. The copy affordance stays hidden until the
/// block is hovered or keyboard or screen-reader focus reaches it (always
/// visible on a touch platform); hidden, a screen reader still reaches it,
/// right before the block's code. [onCopy] is the consumer's clipboard write;
/// the block shows the write's outcome, the check or the failed glyph, for
/// the code block's 1200ms beat.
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

  /// The clipboard write, run once per press.
  ///
  /// The block awaits a returned future and shows the outcome for the code
  /// block's 1200ms beat: the check and `Copied` when the write returns or
  /// completes normally, the error glyph and `Couldn't copy` when it throws
  /// or completes with an error. That error goes to the developer log, never
  /// to `FlutterError.onError`; a write that catches its own error reads as
  /// copied. A press while a write is pending runs nothing. Null hides the
  /// copy button.
  ///
  /// ```dart
  /// CloudyCodeBlock(
  ///   code: 'cargo build --release',
  ///   onCopy: () => Clipboard.setData(
  ///     const ClipboardData(text: 'cargo build --release'),
  ///   ),
  /// )
  /// ```
  final FutureOr<void> Function()? onCopy;

  @override
  State<CloudyCodeBlock> createState() => _CloudyCodeBlockState();
}

class _CloudyCodeBlockState extends State<CloudyCodeBlock> {
  bool _hovered = false;
  bool _copyHovered = false;
  final CloudyCopyBeat _beat = CloudyCopyBeat(
    logName: 'cloudy_xui.CloudyCodeBlock',
  );

  // A desktop reader's cursor on the hidden copy reveals it, as keyboard
  // focus does: the engine reports reader focus as didGainAccessibilityFocus.
  bool _readerFocused = false;
  late final FocusNode _copyFocus = FocusNode();

  bool get _hasHead => widget.fileName != null || widget.language != null;

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  void initState() {
    super.initState();
    _beat.addListener(_handleBeat);
    _copyFocus.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void dispose() {
    _beat.dispose();
    _copyFocus.removeListener(_handleFocusChange);
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    _copyFocus.dispose();
    super.dispose();
  }

  void _handleBeat() {
    if (mounted) setState(() {});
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

  void _setReaderFocused(bool value) {
    if (_readerFocused != value) setState(() => _readerFocused = value);
  }

  void _copy() => _beat.copy(widget.onCopy);

  KeyEventResult _onCopyKey(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(event, takes: true).apply(event, _copy);

  @override
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _buildOnGround));

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // A reader reads the block as one group, head first and then the copy
    // right before the code, as the web's DOM puts `.code-copy` before the
    // `pre`. The default traversal sorts the copy after the code (they share
    // a band and the copy sits right), so the copy and the code carry sort
    // keys. Sort keys order only siblings, and a key on a node that is no
    // boundary lands on the nearest ancestor's node (an app's list item), so
    // the block, the copy-and-code pair and the code are each their own
    // node: no key leaves the block, no sibling block's keys join its group.
    return Semantics(
      container: true,
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_hasHead)
              CloudyCodeHead(
                fileName: widget.fileName,
                language: widget.language,
              ),
            Semantics(
              container: true,
              child: Stack(
                children: [
                  // `pre` wears the scroll-edge fade; the head and the copy
                  // button stay outside the mask.
                  Semantics(
                    container: true,
                    sortKey: const OrdinalSortKey(1),
                    child: CloudyScrollFade(
                      axis: Axis.horizontal,
                      child: Container(
                        key: const ValueKey('cloudyCodePre'),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: p.well,
                          border: Border.all(color: p.lineSoft),
                          borderRadius: _hasHead
                              ? const BorderRadius.vertical(
                                  bottom: Radius.circular(CloudyRadii.r1),
                                )
                              : BorderRadius.circular(CloudyRadii.r1),
                        ),
                        // `pre` is its own scroller: the padding scrolls with
                        // the code, so the text runs up to the border and
                        // fades there.
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: CloudySpace.s4,
                            vertical: CloudySpace.s3,
                          ),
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
                    ),
                  ),
                  if (widget.onCopy != null)
                    Positioned(
                      top: CloudySpace.s2,
                      right: CloudySpace.s2,
                      child: CloudyHitArea(child: _copyButton(p)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _copyButton(CloudyPalette p) {
    final state = _beat.state;
    final failed = state == CloudyCopyBeatState.failed;
    final showing = failed || state == CloudyCopyBeatState.copied;
    final visible =
        _hovered ||
        showing ||
        _copyFocus.hasFocus ||
        _readerFocused ||
        _coarse(context);
    // The web's `.code-copy:focus-visible` paints the text colour and the
    // surface-2 80% fill, the same costume as its `:hover`; `.is-failed`
    // paints danger on that same fill.
    final copyFocused =
        _copyFocus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final emphasized = _copyHovered || copyFocused;
    final color = failed ? p.danger : (emphasized ? p.text : p.text3);
    final fill = emphasized || failed
        ? CloudyMix.tint(p.surface2, 0.8, p.tintGround, p)
        : const Color(0x00000000);
    final size = _coarse(context) ? 44.0 : 24.0;
    // `.code-copy`'s `transition: opacity var(--dur-tint) var(--ease)`: the
    // button fades in on hover and keyboard focus and back out, never in one
    // frame, and the kept fade runs its whole length under the OS
    // remove-animations flag. Hidden, it stays a named node a screen reader
    // reaches, as the web's `opacity: 0` button stays in the accessibility
    // tree.
    return AnimatedOpacityPreserved(
      opacity: visible ? 1 : 0,
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      alwaysIncludeSemantics: true,
      child: Focus(
        focusNode: _copyFocus,
        onKeyEvent: _onCopyKey,
        child: Semantics(
          button: true,
          label: switch (state) {
            CloudyCopyBeatState.copied => 'Copied',
            CloudyCopyBeatState.failed => "Couldn't copy",
            _ => 'Copy code',
          },
          onTap: widget.onCopy == null ? null : _copy,
          sortKey: const OrdinalSortKey(0),
          onDidGainAccessibilityFocus: () => _setReaderFocused(true),
          onDidLoseAccessibilityFocus: () => _setReaderFocused(false),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => _setCopyHovered(true),
            onExit: (_) => _setCopyHovered(false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // The Semantics above carries the tap and the name; the
              // detector's own tap node would be a second, unnamed button.
              excludeFromSemantics: true,
              onTap: _copy,
              // `.code-copy`'s `background` transition.
              child: TweenAnimationBuilderPreserved<Decoration>(
                tween: DecorationTween(
                  end: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(CloudyRadii.pill),
                  ),
                ),
                duration: CloudyMotion.tint,
                curve: CloudyMotion.standard,
                builder: (context, decoration, child) => Container(
                  key: const ValueKey('cloudyCodeCopy'),
                  width: size,
                  height: size,
                  decoration: decoration,
                  child: child,
                ),
                // The web's `.code-copy svg` box: the sprite's `i-copy`, then
                // the check or the failed glyph popping in on the check-pop
                // keyframe (scale 0.6 and opacity 0 up to rest, on Android the
                // scale on the fast spring); reduced motion drops the pop. Its
                // `color` is `.code-copy`'s own transition.
                child: Center(
                  child: TweenAnimationBuilderPreserved<Color?>(
                    tween: ColorTween(end: color),
                    duration: CloudyMotion.tint,
                    curve: CloudyMotion.standard,
                    builder: (context, tint, _) => IconTheme(
                      data: IconThemeData(color: tint ?? color, size: 14),
                      child: CloudyCopyGlyph(state: _beat.state),
                    ),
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
