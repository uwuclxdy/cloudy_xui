// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The avatar family: the initials disc, the size ladder, the overflow chip and
// a presence mark. Both brightnesses, both text scales, on the page and card
// grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'avatar family',
    fileName: 'avatar',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'family',
          childBuilder: () => const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyAvatar(label: 'RO'),
              SizedBox(width: CloudySpace.s2),
              CloudyAvatar(label: 'DM', size: CloudyAvatarSize.sm),
              SizedBox(width: CloudySpace.s2),
              CloudyAvatar(label: 'RO', size: CloudyAvatarSize.lg),
              SizedBox(width: CloudySpace.s2),
              CloudyAvatar(label: 'RO', size: CloudyAvatarSize.xl),
              SizedBox(width: CloudySpace.s2),
              CloudyAvatar(label: '+12', variant: CloudyAvatarVariant.more),
              SizedBox(width: CloudySpace.s2),
              CloudyAvatar(label: 'RO', presence: CloudyAvatarPresence.online),
            ],
          ),
        ),
      ],
    ),
  );
}
