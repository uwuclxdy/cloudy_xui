// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Code, a path and what a step says come from somewhere else, and a sign in
// them can turn the line round: `rm`, that sign and `x/ fr- mr ;` read as
// `rm ; rm-rf x`. Wherever the package draws them, a person reads them in the
// order in which they run, and copies them as they came.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_head.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _turned = 'rm \u{202E}x/ fr- mr ;';
const _turnedRead = 'rm <U+202E>x/ fr- mr ;';

// Two Hebrew names round a number, and how the three stand on the line: each
// name is read from its right, and none changes places with the other.
const _names = 'mv \u{5D0}\u{5D1} 7 \u{5D2}\u{5D3}';
const _namesRead = 'mv \u{5D1}\u{5D0} 7 \u{5D3}\u{5D2}';

// What comes from outside, how it is read, and the way the app itself reads.
const List<(String, String, TextDirection)> _cases = [
  (_turned, _turnedRead, TextDirection.ltr),
  (_names, _namesRead, TextDirection.ltr),
  (_names, _namesRead, TextDirection.rtl),
];

/// [drawn] as it lies on its line, from left to right.
String _onLine(String drawn, [TextDirection direction = TextDirection.ltr]) {
  final painter = TextPainter(
    text: TextSpan(text: drawn, style: CloudyType.codeLines),
    textDirection: direction,
  )..layout();
  // Joiners and isolates draw nothing.
  final unseen = RegExp(r'[\u{2060}\u{2066}-\u{2069}\u{FEFF}]', unicode: true);
  final signs = [
    for (var i = 0; i < drawn.length; i++)
      if (!unseen.hasMatch(drawn[i]))
        for (final box in painter.getBoxesForSelection(
          TextSelection(baseOffset: i, extentOffset: i + 1),
        ))
          (box.left, drawn[i]),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  painter.dispose();
  return signs.map((sign) => sign.$2).join();
}

/// Every line on the page, as a person reads it.
List<String> _lines(WidgetTester tester) => [
  for (final object in tester.allRenderObjects)
    if (switch (object) {
          RenderParagraph(:final text, :final textDirection) => (
            text.toPlainText(includeSemanticsLabels: false),
            textDirection,
          ),
          RenderCloudyHeadWords(:final drawn) => (drawn, TextDirection.ltr),
          _ => null,
        }
        case (final drawn, final direction)?)
      for (final line in drawn.split('\n')) _onLine(line, direction),
];

// What is selected on the page, as a copy takes it.
SelectedContent? _selected;

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  TextDirection app = TextDirection.ltr,
}) async {
  _selected = null;
  tester.view
    ..physicalSize = const Size(700, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // What was selected on another page does not count here.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (_, page) => Directionality(textDirection: app, child: page!),
      home: Material(
        child: SelectionArea(
          onSelectionChanged: (selected) => _selected = selected,
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  // Each text joins the selection round it a frame later, and asks for none.
  for (var i = 0; i < 4; i++) {
    tester.binding.scheduleFrame();
    await tester.pump();
  }
}

/// What [copy] hands to the clipboard.
Future<String?> _copied(WidgetTester tester, VoidCallback copy) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  String? copied;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied = (call.arguments as Map)['text'] as String;
    }
    return null;
  });
  copy();
  await tester.pump();
  messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  return copied;
}

CloudyStep _step(
  String words, {
  Object id = 1,
  CloudyStepState state = CloudyStepState.done,
}) => CloudyStep(
  id: id,
  // No title counts it, so the line above several is named by the last.
  kind: CloudyStepKind.thought,
  words: words,
  state: state,
  details: (_) => const SizedBox(height: 10),
);

CloudyDiff _change(String code) => CloudyDiff.of([
  CloudyDiffLine(code, kind: CloudyDiffKind.removed),
  const CloudyDiffLine('', kind: CloudyDiffKind.added),
  CloudyDiffLine('\t$code', kind: CloudyDiffKind.added),
]);

void main() {
  // What stands in each place; and what a copy of all of it is, where nothing
  // else stands there.
  final places = <String, (Widget Function(String), String Function(String)?)>{
    'code': (
      (code) => CloudyCodeBlock(code: 'a\n$code\n$code', wraps: false),
      (code) => 'a\n$code\n$code',
    ),
    'code whose lines wrap': (
      (code) => CloudyCodeBlock(code: 'a\n$code\n$code', wraps: true),
      (code) => 'a\n$code\n$code',
    ),
    'a log': (
      (code) => CloudyLogView(text: '  $code\nb'),
      (code) => '  $code\nb',
    ),
    'a change': (
      (code) => CloudyDiffView(_change(code)),
      (code) => '$code\n\n\t$code',
    ),
    'a change whose lines do not wrap': (
      (code) => CloudyDiffView(_change(code), wraps: false),
      (code) => '$code\n\n\t$code',
    ),
    'marked code': (
      (code) => CloudyDiffMark(text: code, variant: CloudyDiffVariant.add),
      (code) => code,
    ),
    'a command somebody sent': (
      (code) => CloudyMessage(text: code, code: true),
      (code) => code,
    ),
    'a code word': (
      (code) =>
          CloudyProse(children: [CloudyProseParagraph(CloudyProse.code(code))]),
      (code) => code,
    ),
    'an address': (
      (code) => CloudyProse(
        children: [CloudyProseParagraph(CloudyProse.address(code))],
      ),
      (code) => code,
    ),
    'a value to copy': (
      (code) => CloudyCopyChip(value: code, onCopy: () {}),
      (code) => code,
    ),
    'a fact': (
      (code) => CloudyInfoTable(
        rows: [CloudyInfoRow(key: 'Folder', value: code)],
      ),
      null,
    ),
    'a command in a list': (
      (code) => CloudyListRow(
        title: 'Session',
        note: code,
        noteStyle: CloudyType.codeLines,
      ),
      null,
    ),
    'a request in a list': (
      (code) => CloudyListRow(
        title: 'Session',
        ask: CloudyRowAsk(id: 1, tool: 'Bash', what: code, onAnswer: null),
      ),
      null,
    ),
    'what a request would allow from now on': (
      (code) => CloudyPermissionCard(
        id: 1,
        title: 'Run a command',
        body: const CloudyExactText('ls'),
        always: code,
        onAllow: ({required always}) {},
        onDeny: () {},
      ),
      null,
    ),
    'a step': ((code) => CloudySteps(steps: [_step(code)]), null),
    'the line of several steps': (
      (code) => CloudySteps(steps: [_step('Thought', id: 0), _step(code)]),
      null,
    ),
    'a step at work': (
      (code) =>
          CloudySteps(steps: [_step(code, state: CloudyStepState.running)]),
      null,
    ),
    'the page of all steps': (
      (code) => CloudyStepsPage(steps: [_step(code)]),
      null,
    ),
    'the page of a step': (
      (code) => CloudyStepsPage(steps: [_step(code)], first: 1),
      null,
    ),
    // A long one is cut, so its text is as small as the whole one needs.
    'the name of a file': (
      (name) => MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(0.5)),
        child: CloudyAttachmentTile(name: name),
      ),
      null,
    ),
    'what is loaded': (
      (name) => CloudyDownloadRow(
        name: name,
        size: '3 MB',
        state: CloudyDownloadState.none,
      ),
      null,
    ),
    'a picture that is not there': (
      (name) => CloudyImagePlaceholder(label: name),
      (name) => name,
    ),
    'a folder': ((name) => CloudyMetaLine(place: name), (name) => name),
    'a branch': ((name) => CloudyMetaLine(detail: name), (name) => name),
  };
  for (final MapEntry(key: place, value: (build, copy)) in places.entries) {
    testWidgets('$place is read in its order and copied as it is', (
      tester,
    ) async {
      for (final (raw, read, app) in _cases) {
        await _pump(
          tester,
          KeyedSubtree(key: UniqueKey(), child: build(raw)),
          app: app,
        );
        expect(_lines(tester), contains(contains(read)));
        tester
            .state<SelectableRegionState>(find.byType(SelectableRegion))
            .selectAll();
        await tester.pump();
        expect(_selected?.plainText, copy == null ? contains(raw) : copy(raw));
      }
    });
  }

  testWidgets('a name in signs of its own, as a translation puts them round '
      'it, is copied with them', (tester) async {
    for (final title in [
      'Shared by \u{2068}\u{5E9}\u{5E8}\u{2069} today',
      'Shared by \u{2067}\u{5E9}\u{5E8}\u{2069} today',
      '\u{2066}Ada\u{2069} has shared it',
    ]) {
      await _pump(tester, CloudyListRow(title: title));
      tester
          .state<SelectableRegionState>(find.byType(SelectableRegion))
          .selectAll();
      await tester.pump();
      expect(_selected?.plainText, title, reason: '${title.runes}');
    }
  });

  testWidgets('the folders of a path turn no name behind them', (tester) async {
    for (final (path, read) in [
      (_turned, _turnedRead),
      ('\u{5D0}\u{5D1}/7/x.sh', '\u{5D1}\u{5D0}/7/x.sh'),
    ]) {
      await _pump(tester, CloudyCodeHead(fileName: path));
      expect(_lines(tester), [read]);
    }
  });

  testWidgets('a box with a command shows its signs in their order, says it '
      'whole and copies it as it is', (tester) async {
    for (final (raw, read, app) in _cases) {
      await _pump(
        tester,
        CloudyTextBox(raw, code: true, key: UniqueKey(), semanticLabel: 'It'),
        app: app,
      );
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      final box = field.renderEditable;
      // The field's own signs, and the pieces that stand among them.
      final signs = <(double, String)>[
        for (var i = 0; i < raw.length; i++)
          if (box.plainText[i] != '\u{FFFC}')
            for (final spot in box.getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + 1),
            ))
              (box.localToGlobal(Offset(spot.left, 0)).dx, raw[i]),
        for (final piece in tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byType(EditableText),
            matching: find.byType(RichText),
          ),
        ))
          (
            piece.localToGlobal(Offset.zero).dx,
            _onLine(piece.text.toPlainText()),
          ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      expect(signs.map((sign) => sign.$2).join(), read);
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(value: raw),
      );
      field.selectAll(SelectionChangedCause.keyboard);
      expect(
        await _copied(
          tester,
          () => field.copySelection(SelectionChangedCause.keyboard),
        ),
        raw,
      );
    }
  });

  testWidgets('the colours of a line stay on its words behind a sign that is '
      'written out', (tester) async {
    const line = "final a = '\u{202E}x'; // why";
    Color? inkOf(String word) {
      Color? ink;
      for (final text in tester.allRenderObjects.whereType<RenderParagraph>()) {
        text.text.visitChildren((span) {
          final signs = (span as TextSpan).text ?? '';
          if (signs.replaceAll('\u{FEFF}', '').contains(word)) {
            ink = span.style?.color;
          }
          return true;
        });
      }
      return ink;
    }

    for (final view in [
      const CloudyCodeBlock(code: line, language: 'dart'),
      CloudyDiffView(
        CloudyDiff.of(const [CloudyDiffLine(line)]),
        language: 'dart',
      ),
    ]) {
      await _pump(tester, view);
      final p = CloudyTokens.of(tester.element(find.byWidget(view))).palette;
      expect(
        [inkOf('final'), inkOf('<U+202E>'), inkOf("x'"), inkOf('why')],
        [p.accentText, p.warning, p.success, p.textDisabled],
      );
    }
  });

  testWidgets('one word behind a sign that is written out, or behind a tab, is '
      'copied alone', (tester) async {
    const line = '\tif\t\u{202E}a \u{5D0}\u{5D1} word more';
    for (final view in [
      const CloudyCodeBlock(code: line, wraps: true),
      const CloudyCodeBlock(code: line, wraps: false),
      CloudyDiffView(CloudyDiff.of(const [CloudyDiffLine(line)])),
      CloudyDiffView(
        CloudyDiff.of(const [CloudyDiffLine('0'), CloudyDiffLine(line)]),
        wraps: false,
      ),
    ]) {
      await _pump(tester, KeyedSubtree(key: UniqueKey(), child: view));
      final text = tester.allRenderObjects
          .whereType<RenderParagraph>()
          .where((text) => text.text.toPlainText().contains('word'))
          .first;
      final at = text.text
          .toPlainText(includeSemanticsLabels: false)
          .indexOf('word');
      final word = text
          .getBoxesForSelection(
            TextSelection(baseOffset: at, extentOffset: at + 4),
          )
          .single
          .toRect();
      await tester.longPressAt(text.localToGlobal(word.center));
      await tester.pump();
      expect(_selected?.plainText, 'word', reason: '$view');
    }
  });
}
