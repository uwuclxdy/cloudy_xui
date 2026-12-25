// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What a data table tells a screen reader by itself, once for each change: that
// it loads, and that it could not. Internal: data_table.dart builds with it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/callout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reports what an app left out, once until it is put right, and only in a
/// debug build: a table without its words still works for everybody who sees.
class CloudyTableAsks {
  bool _asked = false;

  /// What was missing is there, or needed no more.
  void answered() => _asked = false;

  /// Reports what [lacks] says; null says that nothing is missing.
  void ask(List<DiagnosticsNode>? lacks) {
    assert(() {
      if (lacks == null) {
        answered();
      } else if (!_asked) {
        _asked = true;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts(lacks),
            stack: StackTrace.current,
            library: 'cloudy_xui',
          ),
        );
      }
      return true;
    }(), 'asks in debug builds only');
  }
}

/// A region a screen reader announces as it comes. Two nodes, because the
/// framework refuses a role and a live region on one, and only a live region
/// speaks on iOS and Android.
class _Announced extends StatelessWidget {
  const _Announced({
    required this.role,
    required this.label,
    required this.child,
  });

  final SemanticsRole role;

  /// What it speaks, with what [child] merges into it; null speaks only that.
  final String? label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    role: role,
    child: Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: child,
    ),
  );
}

/// Says that the table loads. It lies under the whole table: no scroll takes
/// it out of the tree, a touch on a name of a column stays that column's, and
/// one anywhere else reads it.
class CloudyTableLoads extends StatefulWidget {
  /// Speaks [label] while [loading] stands.
  const CloudyTableLoads({
    required this.loading,
    required this.label,
    super.key,
  });

  /// Whether it loads.
  final bool loading;

  /// The words, trimmed before they are spoken.
  final String label;

  @override
  State<CloudyTableLoads> createState() => _CloudyTableLoadsState();
}

class _CloudyTableLoadsState extends State<CloudyTableLoads> {
  final CloudyTableAsks _asks = CloudyTableAsks();

  @override
  Widget build(BuildContext context) {
    final label = widget.label.trim();
    _asks.ask(
      widget.loading && label.isEmpty
          ? [
              ErrorSummary('CloudyDataTable: loadingLabel is blank.'),
              ErrorDescription(
                'The table announces its loading state as a status that '
                'loadingLabel names; a blank one names nothing, so the table '
                'seats no status while it loads.',
              ),
              ErrorHint(
                'Pass loadingLabel, the text the loading status speaks, or '
                "leave it out for the default 'Loading'.",
              ),
            ]
          : null,
    );
    if (!widget.loading || label.isEmpty) return const SizedBox.shrink();
    return _Announced(
      role: SemanticsRole.status,
      label: label,
      child: const SizedBox.expand(key: ValueKey('cloudyTableLoadStatus')),
    );
  }
}

/// Says that the table could not be loaded, over [failure].
///
/// It speaks a set text, never what the failure's own nodes merge into it: text
/// under a node of its own never reaches the region over it. A callout keeps
/// its text out in return, so whoever walks the table meets it once.
class CloudyTableFails extends StatelessWidget {
  /// Speaks for [failure].
  const CloudyTableFails({
    required this.asks,
    required this.failure,
    required this.label,
    super.key,
  });

  /// Whom it asks for words, where the failure has none.
  final CloudyTableAsks asks;

  /// What stands in place of the rows.
  final Widget failure;

  /// The words for a failure that has none the table can read.
  final String? label;

  static List<DiagnosticsNode> _lacks(Widget failure) => [
    ErrorSummary('CloudyDataTable: this failure has no failureLabel.'),
    ...switch (failure) {
      // A strip refuses a title, so its body is all it can say.
      CloudyCallout(strip: true) => [
        ErrorDescription(
          "The table reads a strip failure's alert text from its body, then "
          'its detail; this strip has a blank body.',
        ),
        ErrorHint(
          'Pass failureLabel, the text the failure alert speaks, or give the '
          'strip a body.',
        ),
      ],
      CloudyCallout() => [
        ErrorDescription(
          "The table reads its failure alert's text only from a CloudyCallout "
          "failure's title and body; this CloudyCallout has neither.",
        ),
        ErrorHint(
          'Pass failureLabel, the text the failure alert speaks, or give the '
          'callout a title or a body.',
        ),
      ],
      _ => [
        ErrorDescription(
          "The table reads its failure alert's text only from a CloudyCallout "
          'failure; this failure is a ${failure.runtimeType}.',
        ),
        ErrorHint(
          'Pass failureLabel, the text the failure alert speaks, or pass the '
          'failure as a CloudyCallout.',
        ),
      ],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    final callout = failure is CloudyCallout ? failure : null;
    final spoken = [
      callout?.spokenLines.join('\n') ?? '',
      label?.trim() ?? '',
    ].where((words) => words.isNotEmpty).firstOrNull;
    asks.ask(spoken == null ? _lacks(failure) : null);
    return _Announced(
      role: SemanticsRole.alert,
      label: spoken,
      // The same widget with or without a label, so that one arriving keeps
      // the failure's state. Without one what the failure merges into the
      // region is the most it can speak.
      child: Semantics(
        container: spoken != null,
        child: CloudyAnnouncementOwner(speaks: callout, child: failure),
      ),
    );
  }
}
