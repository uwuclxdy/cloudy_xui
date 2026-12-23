// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyKeycap: the keycap family (components.css "---- Code / kbd ----").
// 11px mono on surface1, a 1px line edge with a 2px bottom edge to suggest the
// physical key, r1 corners.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One widget for the keycap: a `<kbd>` chip.
///
/// ```dart
/// const CloudyKeycap(label: '⌘')
/// ```
class CloudyKeycap extends StatelessWidget {
  /// Constructs a [CloudyKeycap].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyKeycap({required this.label, super.key});

  /// The key name.
  final String label;

  @override
  Widget build(BuildContext context) => cloudyKeycap(context, label);
}

/// The keycap chip on [fill], `--surface-1` by default. Internal: the
/// palette's hints and its Esc chip sit on `--surface-2`, since a surface-1
/// keycap on a surface-1 panel is a border and nothing else.
Widget cloudyKeycap(BuildContext context, String label, {Color? fill}) {
  final p = CloudyTokens.of(context).palette;
  return Container(
    key: const ValueKey('cloudyKeycapBody'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: fill ?? p.surface1,
      border: Border(
        top: BorderSide(color: p.line),
        left: BorderSide(color: p.line),
        right: BorderSide(color: p.line),
        bottom: BorderSide(color: p.line, width: 2),
      ),
      borderRadius: BorderRadius.circular(CloudyRadii.r1),
    ),
    child: Text(label, style: CloudyType.kbd.copyWith(color: p.text3)),
  );
}
