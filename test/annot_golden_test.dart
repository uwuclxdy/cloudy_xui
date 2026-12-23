// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The annotation's two forms, both brightnesses, both text scales, on the page
// and card grounds: the rule under a 240px row, and the mark on one line of a
// log between two plain ones (the bar in the gutter the log's own padding
// leaves, the marked text on the plain lines' column).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Log extends StatelessWidget {
  /// Constructs the three-line log sample.
  // ignore: unnecessary_type_name_in_constructor
  const _Log();

  @override
  Widget build(BuildContext context) {
    final style = CloudyType.code.copyWith(
      color: CloudyTokens.of(context).palette.text2,
      height: 1.6,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: CloudySpace.s4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('14:02:09 build 4812 started', style: style),
          CloudyAnnot(
            variant: CloudyAnnotVariant.mark,
            child: Text('14:02:11 build 4812 rolled out', style: style),
          ),
          Text('14:02:12 cache primed, 412mb', style: style),
        ],
      ),
    );
  }
}

void main() {
  goldenTest(
    'annotation forms',
    fileName: 'annot',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'rule',
          childBuilder: () =>
              const SizedBox(width: 240, child: CloudyAnnot(label: 'rollout')),
        ),
        ...cloudyCorners(namePrefix: 'mark', childBuilder: () => const _Log()),
      ],
    ),
  );
}
