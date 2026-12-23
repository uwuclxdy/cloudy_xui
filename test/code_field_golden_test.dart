// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The code field's states: full, error and busy at rest, both brightnesses,
// both text scales, on the page and card grounds under a fine pointer
// (macOS); and the two focused states, empty and partly typed, one golden per
// corner since focus is single-primary. Motion rests (the spinner, the
// caret's blink), so each capture is the settled frame.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const String _error = 'That code expired. Ask the computer for a new one.';

class _CodeSample extends StatefulWidget {
  /// Constructs a sample holding [text].
  // ignore: unnecessary_type_name_in_constructor
  const _CodeSample({
    required this.text,
    this.focused = false,
    this.errorText,
    this.busy = false,
  });

  final String text;
  final bool focused;
  final String? errorText;
  final bool busy;

  @override
  State<_CodeSample> createState() => _CodeSampleState();
}

class _CodeSampleState extends State<_CodeSample> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );
  final FocusNode _node = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.focused) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _node.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: CloudyCodeField(
      length: 8,
      groups: const [4, 4],
      semanticLabel: 'Pairing code',
      controller: _controller,
      focusNode: _node,
      errorText: widget.errorText,
      busy: widget.busy,
    ),
  );
}

void main() {
  goldenTest(
    'code field full, error and busy',
    fileName: 'code_field_static',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        ...cloudyCorners(
          namePrefix: 'full',
          platform: TargetPlatform.macOS,
          childBuilder: () => const _CodeSample(text: 'K7M4Q9TX'),
        ),
        ...cloudyCorners(
          namePrefix: 'error',
          platform: TargetPlatform.macOS,
          childBuilder: () =>
              const _CodeSample(text: 'K7M4Q9TX', errorText: _error),
        ),
        ...cloudyCorners(
          namePrefix: 'busy',
          platform: TargetPlatform.macOS,
          disableAnimations: true,
          childBuilder: () => const _CodeSample(text: 'K7M4Q9TX', busy: true),
        ),
      ],
    ),
  );

  for (final (state, text) in [('empty', ''), ('typed', 'K7M')]) {
    for (final brightness in Brightness.values) {
      for (final (scaleLabel, scaler) in cloudyGoldenScales) {
        goldenTest(
          'code field focused $state ${brightness.name} $scaleLabel',
          fileName: 'code_field_focus_${state}_${brightness.name}_$scaleLabel',
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: 'focused $state',
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                disableAnimations: true,
                childBuilder: () => _CodeSample(text: text, focused: true),
              ),
            ],
          ),
        );
      }
    }
  }
}
