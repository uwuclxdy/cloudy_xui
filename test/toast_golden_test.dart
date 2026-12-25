// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The toast: words alone, with a sign, a button on their line and under them,
// each ground, and one about something that still runs (its mark at rest).
// Both brightnesses, both text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop() {}

Widget _sample() => const SizedBox(
  width: 340,
  child: Column(
    spacing: CloudySpace.between,
    children: [
      CloudyToast(title: 'A new version is out'),
      CloudyToast(
        title: 'Message copied',
        icon: CloudyIcon(CloudyIcons.copy),
        action: CloudyToastAction(label: 'Undo', onPressed: _noop),
      ),
      CloudyToast(title: 'Connected', variant: CloudyToastVariant.success),
      CloudyToast(
        title: 'The download stopped on its way',
        variant: CloudyToastVariant.danger,
        action: CloudyToastAction(label: 'Try again', onPressed: _noop),
      ),
      CloudyToast(
        title: 'The disk is nearly full',
        message: '12 GB are left for the pictures and films of all computers.',
        variant: CloudyToastVariant.warning,
      ),
      CloudyToast(title: 'Backing up', running: true),
    ],
  ),
);

void main() {
  goldenTest(
    'toasts',
    fileName: 'toast',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: cloudyCorners(
        namePrefix: 'toasts',
        platform: TargetPlatform.android,
        disableAnimations: true,
        childBuilder: _sample,
      ),
    ),
  );
}
