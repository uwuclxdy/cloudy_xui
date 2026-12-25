// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A sample laid out as in a window of a given width.
import 'package:material_ui/material_ui.dart';

/// [child] laid out in a window [width] wide, whatever size the golden
/// renders at.
Widget windowSample(double width, Widget child) {
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: Size(width, 900)),
      child: child,
    ),
  );
}
