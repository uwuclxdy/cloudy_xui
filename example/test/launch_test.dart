// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The launch config's glass check key: CHECK=1, or the macOS hit probe's
// XUI_CHECK shot path, runs the glass check; nothing else does, so an empty
// config opens the gallery.
import 'package:cloudy_xui_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CHECK=1 or an XUI_CHECK path asks for the glass check', () {
    expect(checkWanted({'CHECK': '1'}), isTrue);
    expect(checkWanted({'XUI_CHECK': '/tmp/check.png'}), isTrue);
  });

  test('no key, or CHECK set to anything but 1, leaves the gallery', () {
    expect(checkWanted({}), isFalse);
    expect(checkWanted({'CHECK': '0'}), isFalse);
    expect(checkWanted({'CHECK': ''}), isFalse);
    expect(checkWanted({'BARS': '1'}), isFalse);
  });
}
