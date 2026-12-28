// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The button on iOS 26+: Apple's UIButton (native_control.dart), each variant
// its own glass, at Apple's own size: UIKit draws and hit-tests that box.
// Internal.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The button on iOS 26+: Apple's UIButton takes its own touches, and its own
/// Flutter node reads and presses it; the button keeps its place in the focus
/// order and the keys the drawn one answers, the ring drawn around what UIKit
/// draws.
class CloudyAppleButton extends StatefulWidget {
  /// Constructs the native button.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAppleButton({
    required this.button,
    required this.onPressed,
    required this.focusNode,
    super.key,
  });

  /// What it shows.
  final CloudyButton button;

  /// What a press does: the button's own, or its menu's.
  final VoidCallback? onPressed;

  /// The button's own.
  final FocusNode focusNode;

  @override
  State<CloudyAppleButton> createState() => _CloudyAppleButtonState();
}

class _CloudyAppleButtonState extends State<CloudyAppleButton> {
  // Holds the app's first frame while the glyph renders, so the first frame
  // never shows the button without it.
  CloudyFirstFrameHold? _hold;
  // What native shows: the newest glyph rendered, or none. Once the view is
  // live ([_live]) a new icon still rendering keeps what it shows, so the
  // view stays; before it, [_icon] alone holds the shape while the first
  // glyph renders. [_failed]: the icon's glyph failed, so the button shows
  // no glyph and an icon-only one its name as the title.
  CloudyIcons? _icon;
  Uint8List? _glyph;
  bool _failed = false;
  bool _live = false;

  bool get _enabled => widget.onPressed != null && !widget.button.loading;

  // The press container tracks its own ring on the drawn path.
  bool get _focused =>
      widget.focusNode.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
    _syncGlyph();
    _loadGlyph();
  }

  @override
  void didUpdateWidget(CloudyAppleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.button.icon == oldWidget.button.icon) return;
    _syncGlyph();
    _loadGlyph();
  }

  @override
  void dispose() {
    _hold?.release();
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  void _loadGlyph() {
    final icon = widget.button.icon;
    if (icon == null || cloudyBarGlyphSettled(icon)) return;
    if (!WidgetsBinding.instance.firstFrameRasterized) {
      _hold ??= CloudyFirstFrameHold();
    }
    // A glyph that fails to render is reported there; the button then
    // shows its name instead.
    unawaited(
      cloudyBarGlyphs([icon]).then((_) {
        _hold?.release();
        _hold = null;
        if (mounted) setState(_syncGlyph);
      }),
    );
  }

  void _syncGlyph() {
    final icon = widget.button.icon;
    final glyph = icon == null ? null : cloudyBarGlyph(icon);
    if (icon == null || glyph != null || cloudyBarGlyphSettled(icon)) {
      _failed = icon != null && glyph == null;
      _icon = _failed ? null : icon;
      _glyph = glyph;
    } else if (!_live) {
      _icon = icon;
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(
        event,
        takes: _enabled,
      ).apply(event, widget.onPressed);

  CloudyNativeButton _kind(BuildContext context) {
    final button = widget.button;
    return CloudyNativeButton(
      style: button.variant.name,
      size: switch (button.size) {
        CloudyButtonSize.sm => 'small',
        CloudyButtonSize.md => 'medium',
        CloudyButtonSize.lg => 'large',
      },
      title: button.label ?? (_failed ? button.semanticLabel : null),
      label: button.semanticLabel ?? button.label ?? '',
      icon: _icon,
      glyph: _glyph,
      enabled: widget.onPressed != null,
      loading: button.loading,
      // The fill takes the light theme's deeper sapphire in both themes:
      // Apple's white title on the dark theme's accent measured 2.06:1 on the
      // iOS 27.0 simulator.
      tint: button.variant == CloudyButtonVariant.fill
          ? cloudyLatte.accentHover
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = widget.button;
    final kind = _kind(context);
    final Widget child;
    if (kind.icon != null && kind.glyph == null) {
      // The glyph renders first; the box already holds the button's size.
      final size = kind.measuredSize(MediaQuery.devicePixelRatioOf(context));
      child = SizedBox(width: size?.width ?? 0, height: size?.height ?? 0);
    } else {
      _live = true;
      child = CloudyNativeControl<Never>(
        kind: kind,
        onChanged: null,
        onPressed: _enabled ? widget.onPressed : null,
        focused: _focused,
      );
    }
    return Focus(
      focusNode: widget.focusNode,
      autofocus: button.autofocus,
      canRequestFocus: _enabled,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: _onKeyEvent,
      child: child,
    );
  }
}
