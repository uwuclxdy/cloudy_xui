// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One alchemist config for every golden family. CI goldens (Ahem text, no
// shadows) always run and are committed; platform goldens (real glyphs) run
// only when CLOUDY_XUI_PLATFORM_GOLDENS=1, and only on Linux, so CI never
// compares box-specific glyph rendering. The package's own test bundle
// declares its fonts under their plain family names (the packages/<pkg>/
// namespace only appears when another package consumes it), so this loads
// them under the packaged names the styles resolve, keeping platform goldens
// on real Onest / JetBrains Mono instead of the fallback face.
import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadPackagedFonts();
  await AlchemistConfig.runWithConfig(
    config: AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(
        enabled: Platform.environment['CLOUDY_XUI_PLATFORM_GOLDENS'] == '1',
        platforms: {HostPlatform.linux},
      ),
    ),
    run: testMain,
  );
}

Future<void> _loadPackagedFonts() async {
  final bundle = rootBundle;
  for (final (family, asset) in [
    ('packages/cloudy_xui/Onest', 'fonts/Onest-wght.ttf'),
    ('packages/cloudy_xui/JetBrainsMono', 'fonts/JetBrainsMono-wght.ttf'),
  ]) {
    final loader = FontLoader(family)..addFont(bundle.load(asset));
    await loader.load();
  }
}
