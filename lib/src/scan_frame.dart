// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyScanFrame: the page round a camera that looks for a code. The camera
// itself is the app's.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/balanced_text.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/settling.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A camera over the whole screen, a frame to hold a code in, one line that
/// says what to do, and the way out.
///
/// ```dart
/// CloudyPageRoute<String>(
///   builder: (context) => CloudyScanFrame(
///     camera: MyCamera(onCode: (code) => Navigator.pop(context, code)),
///     hint: ready ? 'Point at the QR code' : 'Starting the camera',
///     onClose: () => Navigator.maybePop(context),
///   ),
/// )
/// ```
///
/// It is dark in both themes, as what a camera shows is, and what lies outside
/// the frame is dimmed. The app closes the page itself once it has a code.
class CloudyScanFrame extends StatelessWidget {
  /// The page round [camera].
  const CloudyScanFrame({
    required this.camera,
    required this.hint,
    required this.onClose,
    super.key,
    this.closeLabel,
  });

  /// The camera's picture, over the whole page; while it is not there yet, or
  /// not allowed, anything else, or an empty box.
  final Widget camera;

  /// What to do, or what it waits for. New words cross over the old ones, and
  /// a screen reader says them.
  final String hint;

  /// Closes the page.
  final VoidCallback onClose;

  /// What a screen reader calls the way out; null is the platform's own word
  /// for closing.
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    const p = cloudyMocha;
    final safe = MediaQuery.paddingOf(context);
    final words =
        closeLabel ?? MaterialLocalizations.of(context).closeButtonTooltip;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0x00000000),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Material(
        color: p.well,
        child: CustomMultiChildLayout(
          delegate: _ScanLayout(safe),
          children: [
            LayoutId(
              id: _Part.camera,
              child: RepaintBoundary(
                // Another view of the app's comes up over the last one.
                child: CloudySwap(
                  state: (camera.runtimeType, camera.key),
                  child: SizedBox.expand(child: camera),
                ),
              ),
            ),
            LayoutId(
              id: _Part.dim,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _FramePainter(
                    dim: p.well.withValues(alpha: 0.62),
                    line: p.ink,
                  ),
                ),
              ),
            ),
            LayoutId(
              id: _Part.hint,
              child: CloudyRoomGround(
                color: p.surface1,
                radius: CloudyRadii.allNested,
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CloudySpace.inset,
                    vertical: 8,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: CloudySwap(
                      state: cloudyWords(hint),
                      focus: false,
                      inTurn: true,
                      alignment: Alignment.topCenter,
                      child: CloudyBalancedText(
                        child: Text(
                          hint,
                          textAlign: TextAlign.center,
                          style: CloudyType.reading.copyWith(color: p.text),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            LayoutId(
              id: _Part.close,
              child: CloudyGround(
                tone: CloudyTone.plain,
                child: CloudyPressable(
                  onPressed: onClose,
                  semanticLabel: words,
                  fill: p.surface1,
                  pressedFill: p.surface2,
                  child: const SizedBox.square(
                    dimension: CloudyControls.button,
                    child: Center(
                      child: CloudyIcon(
                        CloudyIcons.x,
                        size: CloudyIconSize.row,
                        tone: CloudyIconTone.strong,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The frame's edge, and the least it keeps from the screen's sides.
const double _edge = 240;
const double _aside = 48;

/// The frame in a page of [size]: a square a little over the middle, where a
/// phone held at a screen points.
Rect _frameIn(Size size) {
  final edge = math.max<double>(
    0,
    math.min(_edge, math.min(size.width, size.height) - 2 * _aside),
  );
  return Rect.fromCenter(
    center: Offset(size.width / 2, size.height * 0.44),
    width: edge,
    height: edge,
  );
}

enum _Part { camera, dim, hint, close }

class _ScanLayout extends MultiChildLayoutDelegate {
  _ScanLayout(this.safe);

  final EdgeInsets safe;

  @override
  void performLayout(Size size) {
    for (final part in [_Part.camera, _Part.dim]) {
      layoutChild(part, BoxConstraints.tight(size));
      positionChild(part, Offset.zero);
    }
    final frame = _frameIn(size);
    const gap = 24.0;
    final top = frame.bottom + gap;
    final hint = layoutChild(
      _Part.hint,
      BoxConstraints(
        maxWidth: math.max(0, size.width - 2 * CloudySpace.text),
        maxHeight: math.max(0, size.height - top - safe.bottom),
      ),
    );
    positionChild(_Part.hint, Offset((size.width - hint.width) / 2, top));
    layoutChild(_Part.close, BoxConstraints.loose(size));
    positionChild(
      _Part.close,
      Offset(safe.left + CloudySpace.edge, safe.top + CloudySpace.edge),
    );
  }

  @override
  bool shouldRelayout(_ScanLayout oldDelegate) => oldDelegate.safe != safe;
}

/// What lies outside the frame, dimmed, and the frame's four corners.
class _FramePainter extends CustomPainter {
  const _FramePainter({required this.dim, required this.line});

  final Color dim;
  final Color line;

  static const double _arm = 22;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _frameIn(size);
    const round = Radius.circular(CloudyRadii.block);
    final shape = RRect.fromRectAndRadius(frame, round);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(shape),
      Paint()..color = dim,
    );
    if (frame.isEmpty) return;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const r = CloudyRadii.block;
    canvas.translate(frame.center.dx, frame.center.dy);
    final half = frame.width / 2;
    for (var i = 0; i < 4; i++) {
      canvas
        ..drawPath(
          Path()
            ..moveTo(-half, -half + r + _arm)
            ..lineTo(-half, -half + r)
            ..arcToPoint(Offset(-half + r, -half), radius: round)
            ..lineTo(-half + r + _arm, -half),
          stroke,
        )
        ..rotate(math.pi / 2);
    }
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) =>
      oldDelegate.dim != dim || oldDelegate.line != line;
}
