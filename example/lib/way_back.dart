// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The way back on a page that can be the first one of an app.
import 'package:flutter/widgets.dart';

/// What a row that leaves the page does; null on the first page of an app.
VoidCallback? wayBack(BuildContext context) =>
    Navigator.canPop(context) ? () => Navigator.maybePop(context) : null;
