// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The sheet off glass (Android here), open as its own route over a page, at
// its half stop (floating 8px in, --r-3 on top, --r-3 + 8 below) and at its
// full stop (flush, square below, its top at the safe area's), the grabber
// at its top. Both brightnesses, both text scales. The route paints in its
// own Navigator's Overlay, so each sample carries one, with the window and
// its safe area pinned through MediaQuery.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const Size _window = Size(360, 520);

class _Sample extends StatelessWidget {
  /// Constructs one open sheet over a page, in its own navigator.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample();

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: _window,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: _window,
          padding: const EdgeInsets.only(top: 24, bottom: 16),
        ),
        child: Navigator(
          onGenerateInitialRoutes: (navigator, _) => [
            PageRouteBuilder<void>(
              pageBuilder: (context, _, _) => const _Page(),
            ),
            CloudySheetRoute<void>(
              barrierDismissible: true,
              barrierLabel: 'Dismiss',
              themes: InheritedTheme.capture(
                from: navigator.context,
                to: navigator.context,
              ),
              builder: (context, controller) => _Rows(controller: controller),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  /// Constructs the sheet's rows.
  // ignore: unnecessary_type_name_in_constructor
  const _Rows({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.symmetric(horizontal: CloudySpace.s5),
      children: [
        Text(
          'Share deployment',
          style: CloudyType.md.copyWith(
            fontWeight: CloudyType.w600,
            color: p.text,
          ),
        ),
        for (final name in ['Copy link', 'Email', 'Messages', 'Notes'])
          SizedBox(
            height: CloudyControls.minTarget,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(name, style: TextStyle(color: p.text2)),
            ),
          ),
      ],
    );
  }
}

/// The page under the scrim.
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
        padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
        child: Text('Deployments', style: TextStyle(color: p.text)),
      ),
    );
  }
}

GoldenTestGroup _group() => GoldenTestGroup(
  columns: 2,
  children: [
    for (final brightness in Brightness.values)
      for (final (label, scaler) in cloudyGoldenScales)
        cloudyScenario(
          name: '${brightness.name} $label',
          brightness: brightness,
          textScaler: scaler,
          platform: TargetPlatform.android,
          singleGround: true,
          childBuilder: () => const _Sample(),
        ),
  ],
);

void main() {
  goldenTest(
    'sheet at the half stop, tonal',
    fileName: 'sheet_half_tonal',
    builder: _group,
  );

  goldenTest(
    'sheet at the full stop, tonal',
    fileName: 'sheet_full_tonal',
    builder: _group,
    whilePerforming: (tester) async {
      for (final grabber
          in find
              .byKey(const ValueKey('cloudySheetGrabber'))
              .evaluate()
              .toList()) {
        await tester.tap(find.byElementPredicate((e) => e == grabber));
      }
      // The settle's own clock, to rest.
      await tester.pumpAndSettle();
      return null;
    },
  );
}
