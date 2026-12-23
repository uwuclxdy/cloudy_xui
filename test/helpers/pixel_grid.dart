// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

/// [width] rounded up to the pixel grid of a view at [scale] (flutter_test's
/// view runs at 3), as UIKit rounds a control it draws: the smallest whole
/// number of pixels that holds it, a millionth of a pixel over counting as
/// on the grid.
double onPixelGrid(double width, [double scale = 3]) =>
    (width * scale - 1e-6).ceilToDouble() / scale;
