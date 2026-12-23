// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeField for a screen reader and a finger: one text-field node named
// by `semanticLabel` with the code as its value and no node per cell, the
// error announced once and as its own live region (busy hiding it announces
// nothing new), a reader tap focusing it, the field inside a `CloudyField`
// keeping that shape at any depth, the code left to right under right-to-left
// text, the Android 48 ring and the iOS 44 floor, and the node on its box
// after a width or text-scale change.
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_field.dart' show RenderCloudyCodeCells;
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/table_announce.dart';

const String _code = 'K7M4Q9TX';
const String _error = 'That code expired. Ask the computer for a new one.';

Finder get _box => find.byKey(const ValueKey('cloudyCodeBox'));
Finder get _cells => find.byKey(const ValueKey('cloudyCodeCells'));

Widget _app(
  Widget field, {
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 320,
  TextScaler scaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => CloudyHitAreaRouter(
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: child!,
    ),
  ),
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: field),
    ),
  ),
);

CloudyCodeField _field(
  TextEditingController? controller, {
  String? errorText,
  bool busy = false,
  FocusNode? focusNode,
}) => CloudyCodeField(
  length: 8,
  groups: const [4, 4],
  semanticLabel: 'Pairing code',
  errorText: errorText,
  busy: busy,
  controller: controller,
  focusNode: focusNode,
);

TextEditingController _controller(String text) {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  return controller;
}

List<SemanticsNode> _allNodes(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(treeRoot(tester, holder: find.byType(CloudyCodeField)));
  return out;
}

/// The tree as the engine receives it: a node merging its descendants is sent
/// with their data and with no children of its own.
List<SemanticsNode> _engineNodes(
  WidgetTester tester, {
  required Finder holder,
}) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    out.add(n);
    if (n.mergeAllDescendantsIntoThisNode) return;
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(treeRoot(tester, holder: holder));
  return out;
}

void main() {
  testWidgets('a screen reader meets one text field named by semanticLabel '
      'with the code as its value, and no node per cell', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_field(_controller('K7M'))));
    final nodes = _allNodes(tester);
    final fields = [
      for (final n in nodes)
        if (n.getSemanticsData().flagsCollection.isTextField) n,
    ];
    expect(fields, hasLength(1));
    final data = fields.single.getSemanticsData();
    expect(data.label, 'Pairing code');
    expect(data.value, 'K7M');
    for (final n in nodes) {
      final d = n.getSemanticsData();
      for (final char in ['K', '7', 'M']) {
        expect(d.label, isNot(char));
        expect(d.value == char, isFalse);
      }
    }
    handle.dispose();
  });

  testWidgets('errorText arriving is announced once', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    final heard = Announcements(tester, holder: find.byType(CloudyCodeField));
    await heard.pump();
    await heard.show(_app(_field(c, errorText: _error)));
    await heard.show(_app(_field(c, errorText: _error)));
    c.text = 'K7';
    await heard.pump();
    heard.expectHeard([_error]);
    expect(find.text(_error), findsOneWidget);
    handle.dispose();
  });

  testWidgets('busy leaving with the error still set announces nothing new', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    Widget app({required bool busy}) =>
        _app(_field(c, errorText: _error, busy: busy));
    await tester.pumpWidget(app(busy: true));
    final heard = Announcements(tester, holder: find.byType(CloudyCodeField));
    await heard.pump();
    await heard.show(app(busy: false));
    heard.expectHeard([]);
    handle.dispose();
  });

  // A widget between the field and the control must not change what the reader
  // meets: the field finds the control at any depth (its scope), so its own
  // merge never folds the code field's live region in.
  for (final (depth, wrap) in <(String, Widget Function(Widget))>[
    ('a direct child', (child) => child),
    ('under a SizedBox', (child) => SizedBox(width: 280, child: child)),
    (
      'under a Padding',
      (child) => Padding(padding: const EdgeInsets.all(8), child: child),
    ),
    (
      'under a Row with a label',
      (child) => Row(
        children: [
          const Text('Code'),
          Expanded(child: child),
        ],
      ),
    ),
  ]) {
    testWidgets(
      'inside a CloudyField as $depth the field stays one text field named by '
      'its semanticLabel, and the error its own live region',
      (tester) async {
        final handle = tester.ensureSemantics();
        final c = _controller('K7M');
        Widget app(String? error) => _app(
          CloudyField(
            label: 'Pairing code',
            child: wrap(
              CloudyCodeField(
                length: 8,
                groups: const [4, 4],
                semanticLabel: 'Eight character code',
                errorText: error,
                controller: c,
              ),
            ),
          ),
        );
        await tester.pumpWidget(app(null));
        final none = _engineNodes(tester, holder: find.byType(CloudyField));
        final fields = [
          for (final node in none)
            if (node.getSemanticsData().flagsCollection.isTextField) node,
        ];
        expect(fields, hasLength(1), reason: depth);
        expect(
          fields.single.getSemanticsData().label,
          'Eight character code',
          reason: depth,
        );
        // The outer label is its own node, not the field's name.
        expect(
          [
            for (final node in none)
              if (node.getSemanticsData().label == 'Pairing code') node,
          ],
          isNotEmpty,
          reason: depth,
        );
        expect(
          [
            for (final node in none)
              if (node.getSemanticsData().flagsCollection.isLiveRegion) node,
          ],
          isEmpty,
          reason: depth,
        );
        final heard = Announcements(tester, holder: find.byType(CloudyField));
        await heard.pump();
        await heard.show(app(_error));
        heard.expectHeard([_error]);
        final nodes = _engineNodes(tester, holder: find.byType(CloudyField));
        final live = [
          for (final node in nodes)
            if (node.getSemanticsData().flagsCollection.isLiveRegion) node,
        ];
        expect(live, hasLength(1), reason: depth);
        expect(live.single.getSemanticsData().label, _error, reason: depth);
        final field = nodes
            .firstWhere(
              (node) => node.getSemanticsData().flagsCollection.isTextField,
            )
            .getSemanticsData();
        expect(field.label, 'Eight character code', reason: depth);
        expect(field.flagsCollection.isLiveRegion, isFalse, reason: depth);
        handle.dispose();
      },
    );
  }

  // The merge is read when the semantics are built, after the code field
  // counts itself in on its first mount or a dependency change; the swap-out
  // uncounts it before the frame's semantics pass.
  testWidgets('a CloudyCodeField swapped out from under a CloudyField and '
      'back leaves the field merged only while the code field is under it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    Widget app({required bool code}) => _app(
      CloudyField(
        label: 'Pairing code',
        child: code
            ? CloudyCodeField(
                length: 8,
                groups: const [4, 4],
                semanticLabel: 'Eight character code',
                controller: c,
              )
            : const Text('No code field'),
      ),
    );
    List<SemanticsNode> engine() =>
        _engineNodes(tester, holder: find.byType(CloudyField));
    List<SemanticsNode> fields() => [
      for (final node in engine())
        if (node.getSemanticsData().flagsCollection.isTextField) node,
    ];
    await tester.pumpWidget(app(code: true));
    await tester.pump();
    expect(fields(), hasLength(1));
    expect(fields().single.getSemanticsData().label, 'Eight character code');
    await tester.pumpWidget(app(code: false));
    await tester.pump();
    expect(fields(), isEmpty);
    final merged = [
      for (final node in engine())
        if (node.mergeAllDescendantsIntoThisNode &&
            node.getSemanticsData().label.contains('No code field'))
          node,
    ];
    expect(merged, hasLength(1));
    expect(
      merged.single.getSemanticsData().label,
      'Pairing code\nNo code field',
    );
    await tester.pumpWidget(app(code: true));
    await tester.pump();
    expect(fields(), hasLength(1));
    expect(fields().single.getSemanticsData().label, 'Eight character code');
    handle.dispose();
  });

  testWidgets('a code field moved to another slot under one CloudyField keeps '
      'the field unmerged', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    final key = GlobalKey();
    Widget code() => CloudyCodeField(
      key: key,
      length: 8,
      groups: const [4, 4],
      semanticLabel: 'Eight character code',
      controller: c,
    );
    Widget slot(Widget? child) => SizedBox(height: 60, child: child);
    Widget app({required bool first}) => _app(
      CloudyField(
        label: 'Pairing code',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            slot(first ? code() : null),
            const Text('No code field'),
            slot(first ? null : code()),
          ],
        ),
      ),
    );
    List<SemanticsNode> fields() => [
      for (final node in _engineNodes(tester, holder: find.byType(CloudyField)))
        if (node.getSemanticsData().flagsCollection.isTextField) node,
    ];
    await tester.pumpWidget(app(first: true));
    await tester.pump();
    expect(fields(), hasLength(1));
    expect(fields().single.getSemanticsData().label, 'Eight character code');
    await tester.pumpWidget(app(first: false));
    await tester.pump();
    expect(fields(), hasLength(1));
    expect(fields().single.getSemanticsData().label, 'Eight character code');
    handle.dispose();
  });

  testWidgets('removing one of two code fields under a CloudyField leaves the '
      'field as with one', (tester) async {
    final handle = tester.ensureSemantics();
    final first = _controller('K7M');
    final second = _controller('Q9');
    Widget field(String label, TextEditingController c) => CloudyCodeField(
      length: 8,
      groups: const [4, 4],
      semanticLabel: label,
      controller: c,
    );
    Widget app({required bool both}) => _app(
      CloudyField(
        label: 'Pairing code',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field('First code', first),
            if (both) field('Second code', second),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app(both: true));
    await tester.pump();
    var nodes = _engineNodes(tester, holder: find.byType(CloudyField));
    expect(
      {
        for (final node in nodes)
          if (node.getSemanticsData().flagsCollection.isTextField)
            node.getSemanticsData().label,
      },
      {'First code', 'Second code'},
    );
    await tester.pumpWidget(app(both: false));
    await tester.pump();
    nodes = _engineNodes(tester, holder: find.byType(CloudyField));
    final fields = [
      for (final node in nodes)
        if (node.getSemanticsData().flagsCollection.isTextField) node,
    ];
    expect(fields, hasLength(1));
    expect(fields.single.getSemanticsData().label, 'First code');
    expect(
      [
        for (final node in nodes)
          if (!node.mergeAllDescendantsIntoThisNode &&
              node.getSemanticsData().label == 'Pairing code')
            node,
      ],
      isNotEmpty,
      reason: 'the label stays its own node with one code field left',
    );
    handle.dispose();
  });

  testWidgets('an error cleared while busy leaves the tree, and arriving '
      'again announces once', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    Widget app({required bool busy, String? error}) =>
        _app(_field(c, errorText: error, busy: busy));
    await tester.pumpWidget(app(error: _error, busy: true));
    await tester.pump();
    await tester.pumpWidget(app(busy: true));
    await tester.pump();
    expect([
      for (final node in _engineNodes(
        tester,
        holder: find.byType(CloudyCodeField),
      ))
        if (node.getSemanticsData().flagsCollection.isLiveRegion) node,
    ], isEmpty);
    final heard = Announcements(tester, holder: find.byType(CloudyCodeField));
    await heard.pump();
    await heard.show(app(busy: false));
    heard.expectHeard([]);
    await heard.show(app(error: _error, busy: false));
    heard.expectHeard([_error]);
    handle.dispose();
  });

  testWidgets('a reader activating the field focuses it, opens the keyboard '
      'and puts the caret at the end of the code', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(_field(c, focusNode: node)));
    expect(node.hasFocus, isFalse);
    expect(c.selection.isValid, isFalse);
    final field = [
      for (final n in _allNodes(tester))
        if (n.getSemanticsData().flagsCollection.isTextField) n,
    ].single;
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: field.id,
      ),
    );
    await tester.pump();
    expect(node.hasFocus, isTrue);
    expect(c.selection, const TextSelection.collapsed(offset: 3));
    expect(tester.testTextInput.isVisible, isTrue);
    handle.dispose();
  });

  testWidgets('under right-to-left text the code stays left to right with '
      'its groups in order, and ArrowRight moves on through it', (
    tester,
  ) async {
    final c = _controller(_code);
    await tester.pumpWidget(
      _app(Directionality(textDirection: TextDirection.rtl, child: _field(c))),
    );
    final render = tester.renderObject<RenderCloudyCodeCells>(_cells);
    expect(render.cellRect(0).left, 0);
    for (var i = 1; i < 8; i++) {
      expect(
        render.cellRect(i).left,
        greaterThan(render.cellRect(i - 1).right),
        reason: 'cell $i',
      );
      expect(
        render.glyphRect(i)!.left,
        greaterThan(render.glyphRect(i - 1)!.right),
        reason: 'glyph $i',
      );
    }
    // The group break sits between cells 3 and 4.
    expect(render.cellRect(4).left - render.cellRect(3).right, 12);
    await tester.showKeyboard(find.byType(CloudyCodeField));
    c.selection = const TextSelection.collapsed(offset: 2);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(c.selection, const TextSelection.collapsed(offset: 3));
  });

  testWidgets('the ring focuses the field under the router: 48 on Android, 44 '
      'on iOS', (tester) async {
    var gains = 0;
    Widget field() {
      final node = FocusNode();
      addTearDown(node.dispose);
      node.addListener(() {
        if (node.hasFocus) gains++;
      });
      return SizedBox(width: 320, child: _field(null, focusNode: node));
    }

    await expectPhoneRings(
      tester,
      build: field,
      box: _box,
      width: 320,
      count: () => gains,
    );
  });

  testWidgets('iOS: the box draws 36, its ring the 44 floor under the router', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      routedApp(TargetPlatform.iOS, _field(_controller(''))),
    );
    expect(tester.getSize(_box).height, 36);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('the field node stays on its box after a width and a '
      'text-scale change', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _controller('K7M');
    for (final (width, scaler) in [
      (320.0, TextScaler.noScaling),
      (240.0, TextScaler.noScaling),
      (240.0, const TextScaler.linear(2)),
      (320.0, const TextScaler.linear(3)),
    ]) {
      await tester.pumpWidget(_app(_field(c), width: width, scaler: scaler));
      await tester.pump();
      final node = tester.getSemantics(_cells);
      final rect = semanticsRectInView(tester, node);
      final box = tester.getRect(_box);
      // The node's rect crosses the view's 3x pixel ratio and back.
      for (final (side, got, want) in [
        ('left', rect.left, box.left),
        ('top', rect.top, box.top),
        ('right', rect.right, box.right),
        ('bottom', rect.bottom, box.bottom),
      ]) {
        expect(
          got,
          moreOrLessEquals(want, epsilon: 1e-6),
          reason: '$width $scaler $side',
        );
      }
    }
    handle.dispose();
  });
}
