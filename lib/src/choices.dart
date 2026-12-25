// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One of several, with what each means.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/entry.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/moving.dart' show CloudyTileTrack;
import 'package:cloudy_xui/src/select.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// One of several, each with what it means, all of them in sight: up to about
/// seven. The picked one lies on a light, and a tap picks another: the light
/// glides there.
///
/// It is only the list, so it goes wherever one can lie: a menu
/// (`CloudyPanelRoute`), a sheet, a part of a `CloudyBlock` with
/// `CloudySpace.nested` round it, the page itself. A pick closes nothing; in a
/// menu the app pops it in [onSeen]. A typing box brings the whole of it by
/// itself, with a `CloudyComposerPick`.
///
/// ```dart
/// CloudyChoices<Mode>(
///   value: mode,
///   onChanged: (next) => setState(() => mode = next),
///   semanticLabel: 'Permission mode',
///   options: const [
///     CloudySelectOption(
///       value: Mode.ask,
///       label: 'Ask first',
///       note: 'You approve every edit',
///     ),
///     CloudySelectOption(
///       value: Mode.plan,
///       label: 'Plan only',
///       note: 'Reads and plans, changes nothing',
///     ),
///   ],
/// )
/// ```
///
/// With one short word per choice and no meanings, `CloudySegmented` is
/// shorter; where only the pick needs to be in sight, `CloudySelect`.
class CloudyChoices<T> extends StatefulWidget {
  /// A list of [options] with [value] picked.
  const CloudyChoices({
    required this.value,
    required this.options,
    required this.onChanged,
    required this.semanticLabel,
    super.key,
    this.notesAtEnd = false,
    this.onSeen,
  });

  /// The picked option's value; null when none is picked yet, or any value no
  /// option has.
  final T? value;

  /// The options, top to bottom.
  final List<CloudySelectOption<T>> options;

  /// Told the value of an option a person picks, the picked one included.
  /// Null switches every option off.
  final ValueChanged<T>? onChanged;

  /// What a screen reader calls the list.
  final String semanticLabel;

  /// Whether each note stands at the end of its line rather than under its
  /// label, for notes of a few words in a list as wide as the screen. One that
  /// does not fit goes under its label by itself.
  final bool notesAtEnd;

  /// Runs once the light lies on what a person has picked: the moment to close
  /// a menu that holds the list. The picked one tapped again runs it at once,
  /// and a pick the app does not take never does.
  final VoidCallback? onSeen;

  @override
  State<CloudyChoices<T>> createState() => _CloudyChoicesState<T>();
}

class _CloudyChoicesState<T> extends State<CloudyChoices<T>>
    with SingleTickerProviderStateMixin {
  // The way of the light, on its own spring. It runs under reduced motion too,
  // where the light is there at once and the words still change their colour.
  late final CloudyGlide _way = CloudyGlide(vsync: this, value: 1)
    ..addListener(_arrives);

  // What a person has tapped and has not seen picked yet.
  T? _tapped;
  bool _waits = false;

  // From here on the light moves by less than four pixels.
  static const double _there = 0.93;

  void _arrives() {
    if (!_waits || _way.value < _there) return;
    if (widget.value != _tapped) return;
    _waits = false;
    widget.onSeen?.call();
  }

  void _tap(CloudySelectOption<T> option) {
    final again = option.value == widget.value;
    if (!again) cloudySelectionTick(context);
    _tapped = option.value;
    _waits = !again;
    widget.onChanged?.call(option.value);
    // On its way to it already, the light still has to arrive.
    if (!again) return;
    if (_way.value >= _there) {
      widget.onSeen?.call();
    } else {
      _waits = true;
    }
  }

  @override
  void didUpdateWidget(CloudyChoices<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    _way
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyChoices(:options, :value, :onChanged) = widget;
    final picked = onChanged == null
        ? -1
        : options.indexWhere((one) => one.enabled && one.value == value);
    final ground = CloudyGround.maybeOf(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      child: CloudyTileTrack(
        picked: picked < 0 ? null : picked,
        ids: [for (final option in options) option.value as Object? ?? #none],
        fill: CloudyToneFills.of(
          CloudyTone.chosen,
          p,
          nested: ground?.nested ?? false,
        ).rest,
        corners: ground == null ? CloudyRadii.allBlock : CloudyRadii.allNested,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, option) in options.indexed)
              CloudyEntry(
                key: ValueKey(option.value),
                label: option.label,
                note: option.note,
                noteAtEnd: widget.notesAtEnd,
                leading: option.leading,
                semanticLabel: option.semanticLabel,
                picked: option.value == value,
                spot: i,
                checked: option.value == value,
                inGroup: true,
                onPressed: onChanged == null || !option.enabled
                    ? null
                    : () => _tap(option),
              ),
          ],
        ),
      ),
    );
  }
}
