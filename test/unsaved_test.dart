// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyUnsaved: what somebody has typed is never overwritten by what arrives
// from elsewhere, and the way back leads to what is saved now.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _mark = 'Not saved. Undo';

void main() {
  late TextEditingController words;
  setUp(() => words = TextEditingController(text: '80'));
  tearDown(() => words.dispose());

  Widget at(String saved) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 200,
          child: CloudyInput(
            controller: words,
            semanticLabel: 'Limit',
            trailing: CloudyUnsaved(controller: words, saved: saved),
          ),
        ),
      ),
    ),
  );

  testWidgets('new saved words fill a field nobody has changed, and leave one '
      'that holds a draft alone', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(at('80'));
    expect(find.semantics.byLabel(_mark), findsNothing);
    await tester.pumpWidget(at('85'));
    await tester.pumpAndSettle();
    expect(words.text, '85');
    expect(find.semantics.byLabel(_mark), findsNothing);

    await tester.enterText(find.byType(EditableText), '9');
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(_mark), findsOne);
    await tester.pumpWidget(at('70'));
    await tester.pumpWidget(at('60'));
    await tester.pumpAndSettle();
    expect(words.text, '9');
    expect(find.semantics.byLabel(_mark), findsOne);

    await tester.tap(find.bySemanticsLabel(_mark));
    await tester.pumpAndSettle();
    expect(words.text, '60');
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.semantics.byLabel(_mark), findsNothing);
    handle.dispose();
  });

  testWidgets('a letter typed in the frame new saved words arrive in stays', (
    tester,
  ) async {
    await tester.pumpWidget(at('80'));
    await tester.showKeyboard(find.byType(EditableText));
    // Asked for before the frame, so it runs first once the frame is over.
    WidgetsBinding.instance.addPostFrameCallback((_) => words.text = '801');
    await tester.pumpWidget(at('85'));
    await tester.pumpAndSettle();
    expect(words.text, '801');
  });

  testWidgets('saving takes the mark away', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(at('80'));
    await tester.enterText(find.byType(EditableText), '95');
    await tester.pumpAndSettle();
    await tester.pumpWidget(at('95'));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(_mark), findsNothing);
    expect(words.text, '95');
    handle.dispose();
  });
}
