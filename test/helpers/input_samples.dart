// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The input-family golden samples: a deterministic CloudyInput owning its own
// controller, so a golden never leaks one across its frame.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

/// An input sample that owns and disposes its [TextEditingController].
class InputSample extends StatefulWidget {
  /// Constructs the sample.
  // ignore: unnecessary_type_name_in_constructor
  const InputSample({
    super.key,
    this.value = '',
    this.placeholder,
    this.variant = CloudyInputVariant.text,
    this.leading = false,
    this.invalid = false,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
  });

  final String value;
  final String? placeholder;
  final CloudyInputVariant variant;
  final bool leading;
  final bool invalid;
  final bool enabled;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<InputSample> createState() => _InputSampleState();
}

class _InputSampleState extends State<InputSample> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CloudyInput(
      controller: _controller,
      placeholder: widget.placeholder,
      semanticLabel: 'Sample',
      variant: widget.variant,
      leading: widget.leading ? const CloudyIcon(CloudyIcons.search) : null,
      invalid: widget.invalid,
      enabled: widget.enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onChanged: (_) {},
    );
  }
}
