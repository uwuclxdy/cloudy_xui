// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawn alert (Android here), open over a page at a phone width: four
// actions with a message, one a line, cancel last (cancel plain, the preferred
// fill, another normal primary, destructive danger with its sign), and two with
// no message. Both brightnesses, both text scales. The
// route paints in its own Navigator's Overlay, so each sample carries one,
// with the window pinned through MediaQuery.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/alert.dart';
import 'package:cloudy_xui/src/dialog_route.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

// The room from the scrimmed page's edge to its text, in px.
const double _pagePad = 16;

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

class _Sample extends StatelessWidget {
  /// Constructs one open alert over a page, in its own navigator.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample({required this.actions, this.message});

  final List<CloudyAlertAction<String>> actions;
  final String? message;

  static const Size window = Size(390, 460);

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
              opener: navigator.context,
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
        padding: const EdgeInsets.all(_pagePad),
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
        ('four', _Sample(actions: _four, message: 'Its 12 files go too.')),
        ('two, no message', _Sample(actions: _two)),
      ]),
    ),
  );
}
