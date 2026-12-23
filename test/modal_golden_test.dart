// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyModal off glass (Android here), open as its own route over a page:
// the flat scrim, the panel centred in the 16px gutter at a phone width, the
// head under its hairline, the body, the actions end-aligned over theirs.
// Both brightnesses, both text scales. The route paints in its own
// Navigator's Overlay, so each sample carries one, with the window pinned
// through MediaQuery (the width and height rules read it).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/modal.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const Size _window = Size(390, 460);

class _Sample extends StatelessWidget {
  /// Constructs one open modal over a page, in its own navigator.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample();

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: _window,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(size: _window),
        child: Navigator(
          onGenerateInitialRoutes: (navigator, _) => [
            PageRouteBuilder<void>(
              pageBuilder: (context, _, _) => const _Page(),
            ),
            CloudyModalRoute<void>(
              barrierDismissible: true,
              barrierLabel: 'Dismiss',
              themes: InheritedTheme.capture(
                from: navigator.context,
                to: navigator.context,
              ),
              builder: (context) => CloudyModal(
                head: const Text('Discard changes?'),
                body: const Text(
                  'Your edits to the deploy settings will be lost.',
                ),
                actions: [
                  CloudyButton(
                    label: 'Cancel',
                    variant: CloudyButtonVariant.secondary,
                    onPressed: () {},
                  ),
                  CloudyButton(
                    label: 'Discard',
                    variant: CloudyButtonVariant.danger,
                    onPressed: () {},
                  ),
                ],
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
        child: Text('Deployments', style: TextStyle(color: p.text)),
      ),
    );
  }
}

void main() {
  goldenTest(
    'modal, tonal',
    fileName: 'modal_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final (label, scaler) in cloudyGoldenScales)
            cloudyScenario(
              name: 'open ${brightness.name} $label',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.android,
              singleGround: true,
              childBuilder: () => const _Sample(),
            ),
      ],
    ),
  );
}
