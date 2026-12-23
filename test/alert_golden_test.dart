// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawn alert (Android here), open over a page at a phone width: four
// actions with a message stack at the full width, cancel last (cancel
// secondary, the preferred fill, another normal primary, destructive danger);
// two with no message sit in one row, cancel leftmost though passed last,
// under the title's one hairline. A second set: a long label wrapping inside
// its button, and three short actions stacking cancel last in a window wide
// enough for one row. Both brightnesses, both text scales. The
// route paints in its own Navigator's Overlay, so each sample carries one,
// with the window pinned through MediaQuery.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/alert.dart';
import 'package:cloudy_xui/src/modal.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const List<CloudyAlertAction<String>> _four = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(label: 'Archive', value: 'archive'),
  CloudyAlertAction(label: 'Export', value: 'export', preferred: true),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

const List<CloudyAlertAction<String>> _two = [
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
];

const List<CloudyAlertAction<String>> _wrapped = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(
    label: 'Delete the project, its 12 files and every share link forever',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

const List<CloudyAlertAction<String>> _three = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(label: 'Save', value: 'save', preferred: true),
  CloudyAlertAction(
    label: 'Discard',
    value: 'discard',
    role: CloudyAlertRole.destructive,
  ),
];

class _Sample extends StatelessWidget {
  /// Constructs one open alert over a page, in its own navigator.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample({
    required this.actions,
    this.message,
    this.window = const Size(390, 460),
  });

  final List<CloudyAlertAction<String>> actions;
  final String? message;
  final Size window;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: window,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(size: window),
        child: Navigator(
          onGenerateInitialRoutes: (navigator, _) => [
            PageRouteBuilder<void>(
              pageBuilder: (context, _, _) => const _Page(),
            ),
            CloudyModalRoute<String>(
              barrierDismissible: false,
              barrierLabel: 'Dismiss',
              themes: InheritedTheme.capture(
                from: navigator.context,
                to: navigator.context,
              ),
              builder: (context) => CloudyAlertPanel<String>(
                title: 'Delete project?',
                message: message,
                actions: actions,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page under the scrim: the theme's ground with a line of text, so the
/// scrim reads against something.
class _Page extends StatelessWidget {
  /// Constructs the page.
  // ignore: unnecessary_type_name_in_constructor
  const _Page();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ColoredBox(
      color: p.bg,
      child: Padding(
        padding: const EdgeInsets.all(CloudySpace.s4),
        child: Text('Projects', style: TextStyle(color: p.text)),
      ),
    );
  }
}

List<Widget> _corners(List<(String, _Sample)> forms) => [
  for (final (form, sample) in forms)
    for (final brightness in Brightness.values)
      for (final (label, scaler) in cloudyGoldenScales)
        cloudyScenario(
          name: '$form ${brightness.name} $label',
          brightness: brightness,
          textScaler: scaler,
          platform: TargetPlatform.android,
          singleGround: true,
          childBuilder: () => sample,
        ),
];

void main() {
  goldenTest(
    'alert, drawn',
    fileName: 'alert_drawn',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: _corners(const [
        ('stacked', _Sample(actions: _four, message: 'Its 12 files go too.')),
        ('row, no message', _Sample(actions: _two)),
      ]),
    ),
  );

  goldenTest(
    'alert, drawn, a wrapped label and three stacked',
    fileName: 'alert_drawn_wrap_three',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: _corners(const [
        ('wrapped label', _Sample(actions: _wrapped)),
        ('three, wide', _Sample(actions: _three, window: Size(640, 460))),
      ]),
    ),
  );
}
