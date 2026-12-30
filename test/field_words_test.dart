// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A field's own words: a CloudyInput or CloudySelect draws the same as a
// CloudyField round it, a field round either says first and names it once,
// and one with no name says so once in debug.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const List<CloudySelectOption<String>> _options = [
  CloudySelectOption(value: 'a', label: 'Alpha'),
  CloudySelectOption(value: 'b', label: 'Beta'),
];

void _noPick(String value) {}

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

Future<Uint8List> _pixels(WidgetTester tester, Finder finder) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

Widget _clear() => CloudyPressable(
  onPressed: () {},
  semanticLabel: 'Clear',
  child: const SizedBox.square(dimension: 40),
);

class _Counted extends StatefulWidget {
  /// Constructs a widget that counts how many times it is made.
  // ignore: unnecessary_type_name_in_constructor
  const _Counted();

  static int made = 0;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    _Counted.made++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 30);
}

void main() {
  testWidgets('CloudyInput draws its own words to the pixel like a '
      'CloudyField round it', (tester) async {
    final words = TextEditingController(text: 'desk');
    addTearDown(words.dispose);
    for (final (hint, error, done) in [
      ('The computer shows it.', null, null),
      (null, 'Too short.', null),
      ('3 to 12 letters.', null, 'Saved.'),
    ]) {
      Widget field({required bool framed}) => _app(
        RepaintBoundary(
          key: const ValueKey('box'),
          child: framed
              ? CloudyField(
                  label: 'Address',
                  hint: hint,
                  error: error,
                  done: done,
                  child: CloudyInput(
                    controller: words,
                    semanticLabel: 'Address',
                  ),
                )
              : CloudyInput(
                  label: 'Address',
                  hint: hint,
                  error: error,
                  done: done,
                  controller: words,
                  semanticLabel: 'Address',
                ),
        ),
      );
      await tester.pumpWidget(field(framed: true));
      await tester.pumpAndSettle();
      final framed = await _pixels(tester, find.byKey(const ValueKey('box')));
      final framedSize = tester.getSize(find.byType(CloudyField));
      await tester.pumpWidget(field(framed: false));
      await tester.pumpAndSettle();
      final own = await _pixels(tester, find.byKey(const ValueKey('box')));
      expect(own, framed, reason: '$hint $error $done');
      expect(
        tester.getSize(find.byType(CloudyInput)),
        framedSize,
        reason: '$hint $error $done',
      );
      expect(find.text('Address'), findsOneWidget);
    }
  });

  testWidgets('CloudySelect draws its own label and notes to the pixel like '
      'a CloudyField round it', (tester) async {
    for (final (hint, done) in [
      ('Where it deploys.', null),
      (null, 'Saved.'),
    ]) {
      Widget select({required bool framed}) => _app(
        RepaintBoundary(
          key: const ValueKey('box'),
          child: framed
              ? CloudyField(
                  label: 'Environment',
                  hint: hint,
                  done: done,
                  child: const CloudySelect<String>(
                    value: 'a',
                    options: _options,
                    onChanged: _noPick,
                    semanticLabel: 'Environment',
                  ),
                )
              : CloudySelect<String>(
                  label: 'Environment',
                  hint: hint,
                  done: done,
                  value: 'a',
                  options: _options,
                  onChanged: _noPick,
                  semanticLabel: 'Environment',
                ),
        ),
      );
      await tester.pumpWidget(select(framed: true));
      await tester.pumpAndSettle();
      final framedSize = tester.getSize(find.byKey(const ValueKey('box')));
      final framed = await _pixels(tester, find.byKey(const ValueKey('box')));
      await tester.pumpWidget(select(framed: false));
      await tester.pumpAndSettle();
      final own = await _pixels(tester, find.byKey(const ValueKey('box')));
      expect(own, framed, reason: '$hint $done');
      expect(tester.getSize(find.byKey(const ValueKey('box'))), framedSize);
      expect(find.text('Environment'), findsOneWidget);
    }
  });

  testWidgets('a select wrong says so under it, and its trigger takes the '
      'danger ground', (tester) async {
    Widget select(String? error) => _app(
      RepaintBoundary(
        key: const ValueKey('box'),
        child: CloudySelect<String>(
          label: 'Environment',
          error: error,
          value: 'a',
          options: _options,
          onChanged: _noPick,
        ),
      ),
    );
    await tester.pumpWidget(select(null));
    await tester.pumpAndSettle();
    final ok = await _pixels(tester, find.byKey(const ValueKey('box')));
    await tester.pumpWidget(select('Pick another.'));
    await tester.pumpAndSettle();
    expect(find.text('Pick another.'), findsOneWidget);
    final wrong = await _pixels(tester, find.byKey(const ValueKey('box')));
    expect(wrong, isNot(ok));
  });

  testWidgets('a CloudyField round an input says first and names it once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Outer',
          error: 'Bad',
          child: CloudyInput(label: 'Inner', error: 'Worse'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Outer'), findsOneWidget);
    expect(find.text('Inner'), findsNothing);
    expect(find.text('Bad'), findsOneWidget);
    expect(find.text('Worse'), findsNothing);
    final data = tester
        .getSemantics(find.byType(CloudyField))
        .getSemanticsData();
    expect('Outer'.allMatches(data.label).length, 1, reason: data.label);
    expect(data.label, isNot(contains('Inner')));
    expect(data.label, contains('Bad'));
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Outer',
          child: CloudyInput(label: 'Inner', hint: 'Help'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Outer'), findsOneWidget);
    expect(find.text('Help'), findsOneWidget);
    expect(find.text('Inner'), findsNothing);
    handle.dispose();
  });

  testWidgets('a CloudyField round a select says first and names it once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Outer',
          hint: 'Where it goes',
          child: CloudySelect<String>(
            label: 'Inner',
            error: 'Worse',
            value: 'a',
            options: _options,
            onChanged: _noPick,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Outer'), findsOneWidget);
    expect(find.text('Inner'), findsNothing);
    expect(find.text('Worse'), findsOneWidget);
    final data = tester
        .getSemantics(find.byType(CloudyField).first)
        .getSemanticsData();
    expect('Outer'.allMatches(data.label).length, 1, reason: data.label);
    expect(data.label, isNot(contains('Inner')));
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Outer',
          child: CloudySelect<String>(
            label: 'Inner',
            value: 'a',
            options: _options,
            onChanged: _noPick,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Outer'), findsOneWidget);
    expect(find.text('Inner'), findsNothing);
    final again = tester
        .getSemantics(find.byType(CloudyField).first)
        .getSemanticsData();
    expect('Outer'.allMatches(again.label).length, 1, reason: again.label);
    expect(again.label, isNot(contains('Inner')));
    handle.dispose();
  });

  testWidgets('a label names a select, the field round it names every one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySelect<String>(
          label: 'Order',
          value: 'a',
          options: _options,
          onChanged: _noPick,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final data = tester
        .getSemantics(find.byType(CloudySelect<String>))
        .getSemanticsData();
    expect(data.label, contains('Order'));
    expect(data.flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  testWidgets('a field or select with no name reports once in debug, with the '
      'way out', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    for (final (name, unnamed, what) in <(String, Widget, String)>[
      (
        'empty label',
        const CloudyInput(label: ''),
        'CloudyInput: this field has no name',
      ),
      (
        'label-less field',
        const CloudyField(child: CloudyInput()),
        'CloudyInput: this field has no name',
      ),
      (
        'hint-only field',
        const CloudyField(hint: 'Help', child: CloudyInput()),
        'CloudyInput: this field has no name',
      ),
      (
        'empty select',
        const CloudySelect<String>(
          key: ValueKey('select'),
          semanticLabel: '',
          value: 'a',
          options: _options,
          onChanged: _noPick,
        ),
        'CloudySelect: this select has no name',
      ),
      (
        'label-less select field',
        const CloudyField(
          child: CloudySelect<String>(
            value: 'a',
            options: _options,
            onChanged: _noPick,
          ),
        ),
        'CloudySelect: this select has no name',
      ),
    ]) {
      errors.clear();
      await tester.pumpWidget(
        _app(KeyedSubtree(key: UniqueKey(), child: unnamed)),
      );
      await tester.pump();
      await tester.pump();
      expect(errors, hasLength(1), reason: name);
      final said = errors.single.exception.toString();
      expect(said, contains(what), reason: name);
      expect(said, contains('semanticLabel'), reason: name);
      expect(said, contains('CloudyField'), reason: name);
    }
    errors.clear();
    for (final named in <Widget>[
      const CloudyInput(label: 'Name'),
      const CloudyInput(semanticLabel: 'Name'),
      const CloudyField(label: 'Name', child: CloudyInput()),
      const CloudySelect<String>(
        label: 'Environment',
        value: 'a',
        options: _options,
        onChanged: _noPick,
      ),
      const CloudySelect<String>(
        semanticLabel: 'Environment',
        value: 'a',
        options: _options,
        onChanged: _noPick,
      ),
      const CloudyField(
        label: 'Environment',
        child: CloudySelect<String>(
          value: 'a',
          options: _options,
          onChanged: _noPick,
        ),
      ),
    ]) {
      await tester.pumpWidget(
        _app(KeyedSubtree(key: UniqueKey(), child: named)),
      );
      await tester.pumpAndSettle();
      expect(errors, isEmpty, reason: '$named');
    }
  });

  testWidgets('the package names its own fields: the typing box, the search '
      'field and the code field', (tester) async {
    final handle = tester.ensureSemantics();
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    final box = CloudyComposerController();
    addTearDown(box.dispose);
    for (final page in <Widget>[
      CloudyComposer(controller: box, onSend: () {}),
      CloudyComposer(controller: box, onSend: () {}, hint: ''),
      CloudyComposer(controller: box, onSend: () {}, hint: '   '),
      const CloudySearchField(),
      const CloudyCodeField(length: 4, semanticLabel: 'Code'),
    ]) {
      await tester.pumpWidget(
        _app(KeyedSubtree(key: UniqueKey(), child: page)),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(errors, isEmpty, reason: '$page');
      if (page is CloudyComposer) {
        expect(
          tester
              .getSemantics(find.byType(EditableText))
              .getSemanticsData()
              .label,
          'Message',
          reason: '$page',
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
    handle.dispose();
  });

  testWidgets('a field keeps its end control a node of its own, which a '
      'reader tap presses', (tester) async {
    final handle = tester.ensureSemantics();
    List<SemanticsNode> spoken() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node,
    ];
    void readerTap(SemanticsNode node) =>
        tester.binding.platformDispatcher.onSemanticsActionEvent!(
          SemanticsActionEvent(
            type: SemanticsAction.tap,
            viewId: tester.view.viewId,
            nodeId: node.id,
          ),
        );
    final words = TextEditingController(text: 'hunter2');
    addTearDown(words.dispose);
    for (final (name, field, label) in <(String, Widget, String)>[
      (
        'hint',
        CloudyInput(
          controller: words,
          label: 'Password',
          hint: 'Help',
          secret: true,
        ),
        'Password\nHelp',
      ),
      (
        'error',
        CloudyInput(
          controller: words,
          label: 'Password',
          error: 'Too short.',
          secret: true,
        ),
        'Password\nToo short.',
      ),
      (
        'field',
        CloudyField(
          label: 'Password',
          child: CloudyInput(
            controller: words,
            semanticLabel: 'Password',
            secret: true,
          ),
        ),
        'Password',
      ),
    ]) {
      await tester.pumpWidget(
        _app(KeyedSubtree(key: UniqueKey(), child: field)),
      );
      await tester.pumpAndSettle();
      var nodes = spoken();
      expect(nodes.map((node) => node.label), [
        label,
        'Show password',
      ], reason: name);
      final box = nodes.first.getSemanticsData();
      expect(box.flagsCollection.isTextField, isTrue, reason: name);
      expect(box.flagsCollection.isButton, isFalse, reason: name);
      expect(box.value, '\u2022' * 7, reason: name);
      final eye = nodes.last.getSemanticsData();
      expect(eye.flagsCollection.isButton, isTrue, reason: name);
      expect(eye.hasAction(SemanticsAction.tap), isTrue, reason: name);
      readerTap(nodes.last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isFalse,
        reason: name,
      );
      nodes = spoken();
      expect(nodes.map((node) => node.label), [
        label,
        'Hide password',
      ], reason: name);
      readerTap(nodes.last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isTrue,
        reason: name,
      );
    }
    var cleared = 0;
    await tester.pumpWidget(
      _app(
        CloudyInput(
          label: 'Name',
          semanticLabel: 'Name',
          trailing: CloudyPressable(
            onPressed: () => cleared++,
            semanticLabel: 'Clear',
            child: const SizedBox.square(dimension: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final nodes = spoken();
    expect(nodes.map((node) => node.label), ['Name', 'Clear']);
    final box = nodes.first.getSemanticsData();
    expect(box.flagsCollection.isTextField, isTrue);
    expect(box.flagsCollection.isButton, isFalse);
    expect(nodes.last.getSemanticsData().flagsCollection.isButton, isTrue);
    readerTap(nodes.last);
    await tester.pumpAndSettle();
    expect(cleared, 1);
    handle.dispose();
  });

  testWidgets('a CloudyField round a select or a button is no live region, and '
      'the error it comes to changes its node', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (name, child) in <(String, Widget)>[
      (
        'select',
        const CloudySelect<String>(
          value: 'a',
          options: _options,
          onChanged: _noPick,
        ),
      ),
      ('button', CloudyButton(label: 'Go', onPressed: () {})),
    ]) {
      Widget field(String? error) =>
          _app(CloudyField(label: 'Pick', error: error, child: child));
      await tester.pumpWidget(field(null));
      await tester.pumpAndSettle();
      await tester.pumpWidget(field('Pick another.'));
      await tester.pumpAndSettle();
      final data = tester
          .getSemantics(find.byType(CloudyField).first)
          .getSemanticsData();
      expect(data.label, contains('Pick another.'), reason: name);
      for (final node in tester.semantics.simulatedAccessibilityTraversal()) {
        expect(
          node.getSemanticsData().flagsCollection.isLiveRegion,
          isFalse,
          reason: '$name: ${node.label}',
        );
      }
    }
    final words = TextEditingController();
    addTearDown(words.dispose);
    await tester.pumpWidget(
      _app(
        CloudyInput(
          label: 'Name',
          done: 'Saved.',
          controller: words,
          place: CloudyInputPlace.inRow,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'desk');
    await tester.pumpAndSettle();
    final data = tester
        .getSemantics(find.byType(CloudyInput))
        .getSemanticsData();
    expect(data.label, contains('Saved.'));
    expect(data.flagsCollection.isLiveRegion, isFalse);
    handle.dispose();
  });

  testWidgets('an error in a row takes the danger ground as invalid does', (
    tester,
  ) async {
    Widget field({bool invalid = false}) => _app(
      RepaintBoundary(
        key: const ValueKey('box'),
        child: CloudyInput(
          label: 'A',
          error: 'Bad',
          invalid: invalid,
          place: CloudyInputPlace.inRow,
          semanticLabel: 'A',
        ),
      ),
    );
    await tester.pumpWidget(field());
    await tester.pumpAndSettle();
    final error = await _pixels(tester, find.byKey(const ValueKey('box')));
    await tester.pumpWidget(field(invalid: true));
    await tester.pumpAndSettle();
    final both = await _pixels(tester, find.byKey(const ValueKey('box')));
    expect(error, both);
  });

  testWidgets('two boxes in one CloudyField each show their own words, the '
      'field standing round them', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Sign in',
          hint: 'Both are needed.',
          child: Column(
            children: [
              CloudyInput(label: 'Email', error: 'Bad email'),
              CloudyInput(label: 'Password', done: 'Strong.'),
              CloudySelect<String>(
                label: 'Role',
                error: 'Pick one',
                value: 'a',
                options: _options,
                onChanged: _noPick,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (words, inside) in <(String, Type)>[
      ('Sign in', Column),
      ('Both are needed.', Column),
      ('Email', CloudyInput),
      ('Bad email', CloudyInput),
      ('Password', CloudyInput),
      ('Strong.', CloudyInput),
      ('Role', CloudySelect<String>),
      ('Pick one', CloudySelect<String>),
    ]) {
      final text = find.text(words);
      expect(text, findsOneWidget, reason: words);
      final inBox = find.descendant(of: find.byType(inside), matching: text);
      if (inside == Column) {
        expect(inBox, findsNothing, reason: words);
      } else {
        expect(inBox, findsOneWidget, reason: words);
      }
    }
  });

  testWidgets('a CloudyField round a wrapped select keeps the select its own '
      'width and the field words outside the wrapper', (tester) async {
    Widget bare() => MaterialApp(
      theme: buildCloudyTheme(),
      home: const Scaffold(
        body: Center(
          child: CloudySelect<String>(
            value: 'a',
            options: _options,
            onChanged: _noPick,
            semanticLabel: 'Order',
          ),
        ),
      ),
    );
    await tester.pumpWidget(bare());
    await tester.pumpAndSettle();
    final own = tester.getSize(find.byType(CloudySelect<String>));
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Field select',
          hint: 'Where it deploys.',
          child: Align(
            alignment: Alignment.centerLeft,
            child: CloudySelect<String>(
              value: 'a',
              options: _options,
              onChanged: _noPick,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CloudySelect<String>)), own);
    final align = find.byType(Align);
    expect(
      find.descendant(of: align, matching: find.text('Field select')),
      findsNothing,
    );
    expect(
      find.descendant(of: align, matching: find.text('Where it deploys.')),
      findsNothing,
    );
    final label = tester.getRect(find.text('Field select'));
    final note = tester.getRect(find.text('Where it deploys.'));
    final wrapper = tester.getRect(align);
    expect(label.bottom, lessThanOrEqualTo(wrapper.top));
    expect(note.top, greaterThanOrEqualTo(wrapper.bottom));
  });

  testWidgets('two boxes in one field with only a semantic label come to rest, '
      'one with a control at its end or an eye', (tester) async {
    for (final (name, first, second) in <(String, Widget, Widget)>[
      (
        'a control at its end first',
        CloudyInput(semanticLabel: 'Email', trailing: _clear()),
        const CloudyInput(semanticLabel: 'Password'),
      ),
      (
        'an eye last',
        const CloudyInput(semanticLabel: 'Email'),
        const CloudyInput(semanticLabel: 'Password', secret: true),
      ),
      (
        'a control at its end last',
        const CloudyInput(semanticLabel: 'Email'),
        CloudyInput(semanticLabel: 'Password', trailing: _clear()),
      ),
      (
        'an eye first',
        const CloudyInput(semanticLabel: 'Email', secret: true),
        const CloudyInput(semanticLabel: 'Password'),
      ),
    ]) {
      await tester.pumpWidget(
        _app(
          CloudyField(
            label: 'Sign in',
            child: Column(children: [first, second]),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isFalse, reason: name);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('a field label and error are read out over two labelled boxes, '
      'the first with a control at its end', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyField(
          label: 'Sign in',
          error: 'Wrong name or password.',
          child: Column(
            children: [
              CloudyInput(label: 'Email', trailing: _clear()),
              const CloudyInput(label: 'Password', secret: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final spoken = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.getSemanticsData().label,
    ];
    expect(spoken, contains('Sign in'));
    expect(spoken, contains('Wrong name or password.'));
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Wrong name or password.'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a box in a row or without one shows its own words inside a '
      'labelled field', (tester) async {
    final handle = tester.ensureSemantics();
    for (final place in [CloudyInputPlace.inRow, CloudyInputPlace.none]) {
      final where = place.name;
      Future<String> spoken(Widget child) async {
        await tester.pumpWidget(_app(child));
        await tester.pumpAndSettle();
        return [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            node.getSemanticsData().label,
        ].join('\n');
      }

      var said = await spoken(
        CloudyField(
          label: 'Port',
          child: CloudyInput(place: place, error: 'Too low.'),
        ),
      );
      expect(find.text('Too low.'), findsOneWidget, reason: where);
      expect(said, contains('Too low.'), reason: where);
      expect(said, contains('Port'), reason: where);
      expect(
        tester
            .getSemantics(find.byType(EditableText))
            .getSemanticsData()
            .validationResult,
        SemanticsValidationResult.invalid,
        reason: where,
      );

      said = await spoken(
        CloudyField(
          label: 'Port',
          child: CloudyInput(place: place, hint: '1024 to 65535.'),
        ),
      );
      expect(find.text('1024 to 65535.'), findsOneWidget, reason: where);
      expect(said, contains('1024 to 65535.'), reason: where);

      said = await spoken(
        CloudyField(
          child: CloudyInput(place: place, label: 'Port', error: 'Too low.'),
        ),
      );
      expect(find.text('Port'), findsOneWidget, reason: where);
      expect(find.text('Too low.'), findsOneWidget, reason: where);
      expect(said, contains('Port'), reason: where);
      expect(said, contains('Too low.'), reason: where);

      said = await spoken(
        const CloudyField(
          label: 'Port',
          child: CloudySettingRow(
            label: 'Row',
            control: CloudyInput(label: 'Own', error: 'Too low.'),
          ),
        ),
      );
      expect(find.text('Too low.'), findsOneWidget, reason: where);
      expect(said, contains('Too low.'), reason: where);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
    handle.dispose();
  });

  testWidgets('a field error comes and goes with the control at its end kept', (
    tester,
  ) async {
    final error = ValueNotifier<String?>(null);
    addTearDown(error.dispose);
    _Counted.made = 0;
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<String?>(
          valueListenable: error,
          builder: (context, words, _) => CloudyField(
            error: words,
            child: const CloudyInput(
              semanticLabel: 'Name',
              trailing: _Counted(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_Counted.made, 1);
    final kept = tester.state(find.byType(_Counted));
    for (final words in ['Bad', null, 'Worse']) {
      error.value = words;
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_Counted.made, 1, reason: '$words');
      expect(
        identical(tester.state(find.byType(_Counted)), kept),
        isTrue,
        reason: '$words',
      );
      expect(
        find.text(words ?? 'Bad'),
        words == null ? findsNothing : findsOneWidget,
      );
    }
  });
}
