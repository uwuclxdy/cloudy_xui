// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The bar over words that are marked or typed: Flutter's own, in the colours of
// the phone's. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:material_ui/material_ui.dart';

/// Shows [child], a bar of Flutter's, with the colours Android's own bar has.
/// Every other platform's bar stays as it is. Internal.
class CloudyTextBar extends StatelessWidget {
  /// Constructs the widget.
  const CloudyTextBar({required this.child, super.key});

  /// The bar of a [SelectionArea] that has none of its own.
  static Widget ofArea(BuildContext context, SelectableRegionState area) =>
      CloudyTextBar(
        child: const SelectionArea(child: SizedBox.shrink())
            .contextMenuBuilder!(context, area),
      );

  /// The bar of a [TextField] that has none of its own.
  static Widget ofField(BuildContext context, EditableTextState field) =>
      CloudyTextBar(
        child: const TextField().contextMenuBuilder!(context, field),
      );

  /// The bar.
  final Widget child;

  static final ThemeData _light = _phone(Brightness.light, Colors.black);
  static final ThemeData _dark = _phone(Brightness.dark, Colors.white);

  // material_ui holds the ground and the words of Android 14's bar, and draws
  // them in a theme with no colours of its own alone. It does not know that the
  // dots and the arrow are as the words there: `floatingToolbarForegroundColor`
  // in Android's themes.xml.
  static ThemeData _phone(Brightness brightness, Color drawings) => ThemeData(
    brightness: brightness,
    platform: TargetPlatform.android,
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(drawings)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.platform != TargetPlatform.android) return child;
    return Theme(
      data: theme.brightness == Brightness.dark ? _dark : _light,
      child: child,
    );
  }
}
