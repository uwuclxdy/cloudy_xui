// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An app's own file named alert.dart opening alerts from two of its helpers.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';

void showFromA(BuildContext context) {
  unawaited(
    showCloudyAlert<bool>(
      context: context,
      title: 'Keep draft?',
      actions: const [
        CloudyAlertAction(label: 'Keep', value: false),
        CloudyAlertAction(label: 'Discard', value: true),
      ],
    ),
  );
}

void showFromB(BuildContext context) {
  unawaited(
    showCloudyAlert<bool>(
      context: context,
      title: 'Delete?',
      actions: const [
        CloudyAlertAction(label: 'Delete', value: false),
        CloudyAlertAction(label: 'Back', value: true),
      ],
    ),
  );
}
