// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The field family: label over a control, with a hint, and with an error,
// both brightnesses, both text scales, on the page and card grounds. The
// control slot holds a well box (the input family lands in its own commit).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

/// A control-shaped well box, standing in for the input family in the field's
/// own golden. Its width comes from the field (stretch), like the web `.input`.
class _Control extends StatelessWidget {
  /// Constructs the well placeholder.
  // ignore: unnecessary_type_name_in_constructor
  const _Control();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Container(
      height: CloudyControls.md,
      decoration: BoxDecoration(
        color: p.well,
        border: Border.all(color: p.line),
        borderRadius: CloudyRadii.all,
      ),
    );
  }
}

/// A bounded form column, so the field's stretch matches a real form width.
Widget _field(CloudyField field) => SizedBox(width: 260, child: field);

void main() {
  goldenTest(
    'field label, hint and error',
    fileName: 'field',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'label',
          childBuilder: () => _field(
            const CloudyField(label: 'Project name', child: _Control()),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'hint',
          childBuilder: () => _field(
            const CloudyField(
              label: 'Project name',
              hint: 'Lowercase, no spaces',
              child: _Control(),
            ),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'error',
          childBuilder: () => _field(
            const CloudyField(
              label: 'Email address',
              error: 'Enter a valid email address',
              errorIcon: CloudyIcon(CloudyIcons.error),
              child: _Control(),
            ),
          ),
        ),
      ],
    ),
  );
}
