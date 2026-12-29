// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyBarItem: one item of the top bar: the bars take data, not widgets, so
// iOS 26+ can hand them to Apple's own UIKit bars and every other platform
// builds the package's controls from the same data. Also the glyph images the
// native bars take: each sprite glyph rendered once to a template PNG.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyMenuEntry, cloudyOpens;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One item of a `CloudyTopBar`: an action or the CTA.
@immutable
class CloudyBarItem {
  /// Constructs a [CloudyBarItem].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBarItem({
    required this.label,
    this.icon,
    this.onPressed,
    this.menu,
    this.panel,
    this.focusNode,
    this.id,
  }) : assert(
         menu == null && panel == null ||
             onPressed == null && (menu == null || panel == null),
         'CloudyBarItem: a press does one thing; give it onPressed, menu or '
         'panel',
       );

  /// The item's name: shown when the item has no [icon], its accessible name
  /// when it has one.
  final String label;

  /// The glyph the item shows in place of its [label].
  final CloudyIcons? icon;

  /// Invoked on a tap, Enter, or Space. With neither this nor a [menu] nor a
  /// [panel] the item is disabled.
  final VoidCallback? onPressed;

  /// The rows of the menu a press opens, in the place of [onPressed]: see
  /// `CloudyMenuEntry`. One without a row disables the item.
  ///
  /// It opens out of the item, and stays open while the item's [label] or
  /// [icon] changes; out of the bar's own "more" button for an item there was
  /// no room for. Apple's menu hangs from the end of Apple's bar (iOS 26+),
  /// and a screen reader is not told there whether it is open.
  final List<CloudyMenuEntry>? menu;

  /// Builds what stands in the small panel a press opens, in the place of
  /// [onPressed]: see `CloudyButton.panel`. It comes from where a [menu] does.
  final WidgetBuilder? panel;

  /// Whether a press opens something, or would if that had a row. Internal.
  @internal
  bool get opens => menu != null || panel != null;

  /// Whether a press does anything now. Internal.
  @internal
  bool get acts => opens ? cloudyOpens(menu, panel) : onPressed != null;

  /// The focus node of the item's button, for an app that moves the focus to
  /// it; the bar makes its own when null. Apple's bar (iOS 26+) takes no
  /// focus, and an item folded into the overflow menu has no button.
  final FocusNode? focusNode;

  /// What a page or a dialog opened by it grows out of; the item's own [menu]
  /// or [panel] needs none. Apple's bar (iOS 26+) has no such place, and there
  /// they come by themselves.
  final Object? id;
}

/// The glyph box the native bars draw: `.icon-lg`, the ladder's 20px rung.
const double _glyphPoints = 20;

/// The scale the glyph images carry (UIKit reads them at 3x).
const double _glyphScale = 3;

final Map<CloudyIcons, Uint8List> _glyphs = {};
final Map<CloudyIcons, Future<void>> _pending = {};
// Glyphs whose render failed, reported once and never retried.
final Set<CloudyIcons> _failed = {};

/// [icon]'s template image, once [cloudyBarGlyphs] has rendered it.
Uint8List? cloudyBarGlyph(CloudyIcons icon) => _glyphs[icon];

/// Whether [icon]'s render is over: its image is there, or its render
/// failed and was reported, and the control shows without it.
bool cloudyBarGlyphSettled(CloudyIcons icon) =>
    _glyphs.containsKey(icon) || _failed.contains(icon);

/// Renders every glyph of [icons] not rendered yet: a black stroke on clear,
/// 20pt at 3x, the sprite's own stroke scaled to the box. Never fails, over
/// any mix of settled and pending glyphs in any order: a render that throws
/// is reported (library `cloudy_xui`, the glyph named) and settles without
/// its image.
Future<void> cloudyBarGlyphs(Iterable<CloudyIcons> icons) =>
    Future.wait([for (final icon in icons) ?_render(icon)]);

/// Stands in for the glyph renderer in a test. Internal.
@visibleForTesting
Future<Uint8List> Function(CloudyIcons icon)? debugCloudyGlyphRenderer;

/// Drops every rendered, pending and failed glyph. Internal.
@visibleForTesting
void debugCloudyGlyphsReset() {
  _glyphs.clear();
  _pending.clear();
  _failed.clear();
}

/// [icon]'s render, or null once it has settled, so a settled glyph joins
/// no `Future.wait`.
Future<void>? _render(CloudyIcons icon) {
  if (cloudyBarGlyphSettled(icon)) return null;
  return _pending[icon] ??= () async {
    try {
      _glyphs[icon] = await (debugCloudyGlyphRenderer ?? _draw)(icon);
    } on Object catch (error, stack) {
      _failed.add(icon);
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'cloudy_xui',
          context: ErrorDescription(
            'while rendering the ${icon.name} glyph for a native control; '
            'the control shows without it',
          ),
        ),
      );
    } finally {
      unawaited(_pending.remove(icon));
    }
  }();
}

Future<Uint8List> _draw(CloudyIcons icon) async {
  const px = _glyphPoints * _glyphScale;
  final recorder = ui.PictureRecorder();
  const scale = px / 16;
  final canvas = Canvas(recorder)..scale(scale, scale);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = cloudyIconStrokeWidth(px) / scale
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF000000);
  for (final path in cloudyIconPaths(icon)) {
    canvas.drawPath(path, paint);
  }
  final image = await recorder.endRecording().toImage(px.toInt(), px.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
