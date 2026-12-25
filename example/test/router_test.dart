// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every app in the example holds exactly one hit area router, so its Android
// controls take a tap in their 48dp ring: each app widget is pumped, and a
// source count keeps a new app widget (a Material, Cupertino or plain
// `WidgetsApp`, its router form too) from joining lib/ unswept.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/alert.dart';
import 'package:cloudy_xui_example/bars.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/main.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:cloudy_xui_example/panels.dart';
import 'package:cloudy_xui_example/show_app.dart';
import 'package:cloudy_xui_example/show_frame.dart';
import 'package:cloudy_xui_example/show_list.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/inert.dart';

/// Every app widget in lib/, one per `MaterialApp`.
const _apps = <(String, Widget)>[
  ('AlertApp', AlertApp()),
  ('BarsApp', BarsApp()),
  ('CheckApp', CheckApp()),
  ('ControlsApp', ControlsApp()),
  ('FrameApp', FrameApp()),
  ('GalleryApp', GalleryApp()),
  ('ListShowApp', ListShowApp()),
  ('OverlaysApp', OverlaysApp()),
  ('PanelsApp', PanelsApp()),
  ('StudioApp', StudioApp()),
];

/// An app widget's constructor call, its `.router` form included.
final _appCall = RegExp(
  r'\b(?:MaterialApp|CupertinoApp|WidgetsApp)\s*(?:\.\s*router\s*)?\(',
);

/// How many app widgets [source] constructs outside its comments and strings.
int _appCalls(String source) => _appCall.allMatches(codeOnly(source)).length;

void main() {
  test('the counter finds each app constructor call', () {
    for (final call in [
      'MaterialApp(',
      'MaterialApp.router(',
      'MaterialApp\n    .router(',
      'CupertinoApp(',
      'CupertinoApp.router(',
      'WidgetsApp(',
      'WidgetsApp.router(',
      'const MaterialApp (',
    ]) {
      expect(_appCalls('final app = $call home: x);'), 1, reason: call);
    }
    expect(_appCalls('MaterialApp(a) + CupertinoApp(b)'), 2);
  });

  test('the counter skips comments, strings and other names', () {
    for (final source in [
      '// Wrap the page in MaterialApp(builder: ...)',
      '/* CupertinoApp.router( */',
      "final s = 'WidgetsApp(';",
      'final s = "MaterialApp.router(";',
      "final s = r'MaterialApp(';",
      "final s = '''\nMaterialApp(\n''';",
      'MaterialAppTheme(); MyMaterialApp(); MaterialApp; WidgetsAppState()',
    ]) {
      expect(_appCalls(source), 0, reason: source);
    }
    expect(_appCalls("final s = 'a'; MaterialApp(home: x);"), 1);
  });

  test('the sweep lists one app per app widget constructed in lib/', () {
    final calls = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          _appCalls(file.readAsStringSync()),
    ].fold(0, (a, b) => a + b);
    expect(calls, _apps.length);
  });

  for (final (name, app) in _apps) {
    testWidgets('$name holds exactly one hit area router', (tester) async {
      await tester.pumpWidget(app);
      await tester.pump();
      expect(find.byType(CloudyHitAreaRouter), findsOneWidget);
    });
  }
}
