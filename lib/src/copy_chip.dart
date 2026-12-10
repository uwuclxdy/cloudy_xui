// CloudyCopyChip: the copy chip (components.css `.copy-chip`,
// `.copy-chip-fill > .copy-chip-value` and `.copy-chip-btn`). A mono value on
// the well, 1px line-soft border, --r-1, the --space-2 start padding and gap,
// and a bare 24px copy button stretched to the chip's height at its end. The
// whole chip is one press target: a tap anywhere on it copies through onCopy,
// and the glyph swaps to its check, or to its error glyph in danger when the
// write fails, for the code block's 1200ms hold.
//
// The value wraps only between its dot-ended segments (`.copy-chip-fill`'s
// wrap at a dot): each segment, its dot included, is one piece that never
// breaks while it fits the line, and a piece wider than the line breaks
// inside itself, keeping every character. The pieces lay out left to right
// whatever the ambient direction, so an address reads in its own order.
import 'dart:async';
import 'dart:developer' as developer;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// One widget for the copy chip: a machine value (a host, a commit, a token)
/// with its copy button, the whole chip one press target. [onCopy] is the
/// consumer's clipboard write; the chip shows its outcome, the check or the
/// failed glyph, for the code block's 1200ms beat.
///
/// ```dart
/// CloudyCopyChip(value: 'box.example.ts.net:8443', onCopy: copyHost)
/// ```
class CloudyCopyChip extends StatefulWidget {
  /// Constructs a [CloudyCopyChip].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCopyChip({
    required this.value,
    required this.onCopy,
    super.key,
    this.copyLabel = 'Copy',
  });

  /// The value the chip shows and a screen reader reads as the chip's value.
  final String value;

  /// The clipboard write, run once per press.
  ///
  /// The chip awaits a returned future and shows the outcome for the code
  /// block's 1200ms beat: the check and `Copied` when the write returns or
  /// completes normally, the error glyph and `Couldn't copy` when it throws or
  /// completes with an error. That error goes to the developer log, never to
  /// `FlutterError.onError`; a write that catches its own error reads as
  /// copied. A press while a write is pending runs nothing. Null disables the
  /// chip.
  ///
  /// ```dart
  /// CloudyCopyChip(
  ///   value: 'box.example.ts.net:8443',
  ///   onCopy: () => Clipboard.setData(
  ///     const ClipboardData(text: 'box.example.ts.net:8443'),
  ///   ),
  /// )
  /// ```
  final FutureOr<void> Function()? onCopy;

  /// The chip's accessible name, `Copy` by default; it reads `Copied` for
  /// the hold after a successful copy and `Couldn't copy` after a failed one.
  final String copyLabel;

  @override
  State<CloudyCopyChip> createState() => _CloudyCopyChipState();
}

class _CloudyCopyChipState extends State<CloudyCopyChip> {
  final FocusNode _focus = FocusNode();
  final StaticSelectionContainerDelegate _selection =
      StaticSelectionContainerDelegate();
  Timer? _hold;
  _Beat _beat = _Beat.rest;
  bool _pending = false;

  @override
  void dispose() {
    _hold?.cancel();
    _focus.dispose();
    _selection.dispose();
    super.dispose();
  }

  // The code block's hold (ui.js `initCodeCopy`): the check or the failed
  // glyph and its label stand 1200ms from the write's outcome, and a copy
  // inside the hold restarts it.
  void _copy() {
    final copy = widget.onCopy;
    if (copy == null || _pending) return;
    _pending = true;
    FutureOr<void>? outcome;
    try {
      outcome = copy();
    } on Object catch (error, stack) {
      developer.log(
        'onCopy failed',
        name: 'cloudy_xui.CloudyCopyChip',
        error: error,
        stackTrace: stack,
      );
      _settle(failed: true);
      return;
    }
    if (outcome is Future) {
      unawaited(
        outcome.then<void>(
          (_) => _settle(failed: false),
          onError: (Object error, StackTrace stack) {
            developer.log(
              'onCopy failed',
              name: 'cloudy_xui.CloudyCopyChip',
              error: error,
              stackTrace: stack,
            );
            _settle(failed: true);
          },
        ),
      );
    } else {
      _settle(failed: false);
    }
  }

  // The outcome stands for the hold, then the copy glyph fades back in.
  void _settle({required bool failed}) {
    if (!mounted) return;
    _pending = false;
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() => _beat = _Beat.returning);
    });
    setState(() => _beat = failed ? _Beat.failed : _Beat.copied);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudySmallTargets(
      child: CloudyPress(
        onPressed: widget.onCopy == null ? null : _copy,
        focusNode: _focus,
        // No jelly press: the web's press block names `.btn` and `.tab-box`.
        squash: false,
        semanticLabel: switch (_beat) {
          _Beat.copied => 'Copied',
          _Beat.failed => "Couldn't copy",
          _ => widget.copyLabel,
        },
        semanticValue: widget.value,
        builder:
            (context, {required hovered, required pressed, required focused}) =>
                cloudyFocusRing(
                  focused: focused,
                  accent: p.accent,
                  radius: CloudyRadii.r1,
                  keyline: p.bg,
                  child: _chip(context, p, emphasized: hovered || focused),
                ),
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    CloudyPalette p, {
    required bool emphasized,
  }) {
    return DecoratedBox(
      key: const ValueKey('cloudyCopyChipBox'),
      decoration: BoxDecoration(
        color: p.well,
        border: Border.all(color: p.lineSoft),
        borderRadius: BorderRadius.circular(CloudyRadii.r1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(1),
        // The button stretches to the chip's height (`align-self:
        // stretch`), the value centres on it (`align-items: center`).
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: CloudySpace.s2,
                    end: CloudySpace.s2,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 1,
                    child: _value(context, p),
                  ),
                ),
              ),
              _button(context, p, emphasized: emphasized),
            ],
          ),
        ),
      ),
    );
  }

  Widget _value(BuildContext context, CloudyPalette p) {
    final style = CloudyType.data.copyWith(height: 1.6, color: p.text2);
    // A piece lays out whole: the chip's own width decides its line breaks.
    // `Text.build` reads a style's overflow before the `DefaultTextStyle`'s,
    // so the style is rebuilt with its overflow reset, and the fresh
    // `DefaultTextStyle` clears maxLines and softWrap by its own defaults.
    final ambient = DefaultTextStyle.of(context);
    // Under a `SelectionArea` the pieces select as one run: on their own, the
    // area orders each piece by its own box, so a key beside a wrapped value
    // would land between its lines in a copy.
    return SelectionContainer(
      delegate: _selection,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: DefaultTextStyle(
          style: ambient.style.copyWith(overflow: TextOverflow.visible),
          textAlign: ambient.textAlign,
          textWidthBasis: ambient.textWidthBasis,
          textHeightBehavior: ambient.textHeightBehavior,
          overflow: TextOverflow.visible,
          child: Wrap(
            children: [
              for (final piece in _pieces(widget.value))
                _WholePiece(child: Text(piece, style: style)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(
    BuildContext context,
    CloudyPalette p, {
    required bool emphasized,
  }) {
    // `.copy-chip-btn`'s rest --text-3, the neutral hover's --text on
    // --surface-2, `.copy-chip.is-copied`'s --success, and
    // `.copy-chip.is-failed`'s --danger.
    final color = switch (_beat) {
      _Beat.copied => p.success,
      _Beat.failed => p.danger,
      _ => emphasized ? p.text : p.text3,
    };
    final fill = emphasized ? p.surface2 : p.surface2.withValues(alpha: 0);
    return TweenAnimationBuilderPreserved<Decoration>(
      tween: DecorationTween(
        end: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(CloudyRadii.r1),
        ),
      ),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      // The button holds no text, so it answers a dry baseline with none,
      // as the chip's row asks one of every child.
      builder: (context, decoration, child) => IgnoreBaseline(
        child: Container(
          key: const ValueKey('cloudyCopyChipButton'),
          width: 24,
          constraints: const BoxConstraints(minHeight: 24),
          alignment: Alignment.center,
          decoration: decoration,
          child: child,
        ),
      ),
      child: TweenAnimationBuilderPreserved<Color?>(
        tween: ColorTween(end: color),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        builder: (context, tint, _) => IconTheme(
          data: IconThemeData(color: tint ?? color, size: 14),
          child: _glyph(context),
        ),
      ),
    );
  }

  // The check or the failed glyph pops in on `.code-copy`'s check-pop (scale
  // 0.6 and opacity 0 up to rest; on Android the scale on the fast spring),
  // and the copy glyph fades back in when the hold ends. Reduced motion drops
  // both, as the web's `animation: none` does.
  Widget _glyph(BuildContext context) {
    final reduce = cloudyReduceMotion(context);
    if (_beat == _Beat.rest) return const CloudyIcon(CloudyIcons.copy);
    final pop = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
    );
    final glyph = switch (_beat) {
      _Beat.copied => CloudyIcons.check,
      _Beat.failed => CloudyIcons.error,
      _ => null,
    };
    final icon = glyph == null
        ? const CloudyIcon(CloudyIcons.copy)
        : TweenAnimationBuilderPreserved<double>(
            tween: Tween<double>(begin: reduce ? 1 : 0, end: 1),
            duration: reduce ? Duration.zero : pop.duration,
            curve: reduce ? Curves.linear : pop.move,
            builder: (context, t, child) =>
                Transform.scale(scale: 0.6 + 0.4 * t, child: child),
            child: CloudyIcon(glyph),
          );
    return TweenAnimationBuilderPreserved<double>(
      key: ValueKey(_beat),
      tween: Tween<double>(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : CloudyMotion.near,
      curve: reduce ? Curves.linear : CloudyMotion.easeOut,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: icon,
    );
  }
}

/// The chip's glyph and label: its rest look, the hold's check or failed
/// glyph, or the copy glyph fading back in.
enum _Beat { rest, copied, failed, returning }

/// One dot-ended piece of the chip's value, laid out whole: its minimum
/// intrinsic width is its full width, so the chip's own minimum holds the
/// widest piece even when the piece has a break opportunity inside it (an
/// ideograph, a space), and the info table's value floor holds the chip.
class _WholePiece extends SingleChildRenderObjectWidget {
  /// Constructs the piece box.
  // ignore: unnecessary_type_name_in_constructor
  const _WholePiece({required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderWholePiece();
}

class _RenderWholePiece extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) =>
      child?.getMaxIntrinsicWidth(height) ?? 0.0;
}

/// [value] cut into the pieces the chip lays out: one per dot-ended segment,
/// the dot (with any mark it carries) ending its piece, cut only between
/// grapheme clusters.
List<String> _pieces(String value) {
  final pieces = <String>[];
  final piece = StringBuffer();
  for (final cluster in value.characters) {
    piece.write(cluster);
    if (cluster.startsWith('.')) {
      pieces.add(piece.toString());
      piece.clear();
    }
  }
  if (piece.isNotEmpty || pieces.isEmpty) pieces.add(piece.toString());
  return pieces;
}
