// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySearchField: clearing it empties the search and nothing else.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

void main() {
  testWidgets(
    'its button clears it, tells the app, and leaves it the focus and '
    'the keyboard; an empty field offers none',
    (tester) async {
      final handle = tester.ensureSemantics();
      final heard = <String>[];
      final words = TextEditingController();
      addTearDown(words.dispose);
      await tester.pumpWidget(
        _app(CloudySearchField(controller: words, onChanged: heard.add)),
      );
      expect(find.semantics.byLabel('Clear'), findsNothing);
      final end = tester.getRect(find.byType(CloudySearchField)).centerRight;
      await tester.enterText(find.byType(EditableText), 'drill');
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Clear'), findsOne);
      await tester.tapAt(end - const Offset(26, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(words.text, '');
      expect(heard, ['drill', '']);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.semantics.byLabel('Clear'), findsNothing);
      // The same place is the field's again.
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.tapAt(end - const Offset(26, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(heard, ['drill', '']);
      handle.dispose();
    },
  );
}
