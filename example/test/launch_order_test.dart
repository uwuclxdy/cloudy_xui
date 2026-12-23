// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The launch config picks one screen: the first it names in the order alert,
// overlays, controls, panels, bars, phone, glass check, and the gallery when
// it names none.
import 'package:cloudy_xui_example/alert.dart';
import 'package:cloudy_xui_example/bars.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/main.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:cloudy_xui_example/panels.dart';
import 'package:cloudy_xui_example/phone_sessions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each screen's launch key, first wins.
const _order = <(String, Type)>[
  ('ALERT', AlertApp),
  ('OVERLAYS', OverlaysApp),
  ('CONTROLS', ControlsApp),
  ('PANELS', PanelsApp),
  ('BARS', BarsApp),
  ('PHONE', PhoneApp),
  ('CHECK', CheckApp),
];

void main() {
  test('no screen key launches the gallery', () {
    expect(launchApp({}).runtimeType, GalleryApp);
    expect(launchApp({'CHECK': '0', 'BARS': ''}).runtimeType, GalleryApp);
  });

  test('one screen key launches that screen', () {
    for (final (key, app) in _order) {
      expect(launchApp({key: '1'}).runtimeType, app, reason: key);
    }
    expect(launchApp({'XUI_CHECK': '/tmp/check.png'}).runtimeType, CheckApp);
  });

  test('of two screen keys the earlier screen launches', () {
    for (var i = 0; i < _order.length; i++) {
      for (var j = i + 1; j < _order.length; j++) {
        final (first, app) = _order[i];
        final (later, _) = _order[j];
        expect(
          launchApp({later: '1', first: '1'}).runtimeType,
          app,
          reason: '$first over $later',
        );
      }
    }
  });
}
