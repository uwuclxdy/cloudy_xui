// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The lines of a CloudyInput as they grow, close and scroll: what a person
// types stays in sight in every frame, a change of mind goes on from where the
// box stands, nothing the person typed, selected or focused is lost while the
// surface round the field moves, and a list keeps what a finger holds.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';

const Duration _frame = Duration(milliseconds: 8);
const double _line = 22;

Finder _box() => find.byKey(const ValueKey('cloudyInputBox'));

Widget _app(Widget child, {double scale = 1, bool reduce = false}) =>
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduce,
            ),
            child: child,
          ),
        ),
      ),
    );

Widget _alone(Widget field) =>
    Center(child: SizedBox(width: 320, child: field));

CloudyInput _field(
  TextEditingController words, {
  FocusNode? focus,
  int? minLines = 1,
  int? maxLines = 6,
  CloudyInputPlace? place,
  EdgeInsets scrollPadding = const EdgeInsets.all(20),
}) => CloudyInput(
  controller: words,
  focusNode: focus,
  semanticLabel: 'Draft',
  variant: CloudyInputVariant.multiline,
  minLines: minLines,
  maxLines: maxLines,
  place: place,
  scrollPadding: scrollPadding,
);

String _rows(int count) =>
    [for (var i = 1; i <= count; i++) 'line $i'].join('\n');

TextEditingController _words([String text = '']) {
  final words = TextEditingController.fromValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
  addTearDown(words.dispose);
  return words;
}

FocusNode _node() {
  final node = FocusNode();
  addTearDown(node.dispose);
  return node;
}

void _type(WidgetTester tester, String text) =>
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );

double _height(WidgetTester tester) => tester.getSize(_box()).height;

RenderEditable _editable(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

/// Where the text at [offset] is drawn on the screen: its line's box.
Rect _lineAt(WidgetTester tester, int offset) {
  final editable = _editable(tester);
  final foot = editable
      .getEndpointsForSelection(TextSelection.collapsed(offset: offset))
      .first
      .point;
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    Rect.fromLTWH(
      foot.dx,
      foot.dy - editable.preferredLineHeight,
      1,
      editable.preferredLineHeight,
    ),
  );
}

/// The caret as the framework paints it.
Rect _caret(WidgetTester tester) {
  final editable = _editable(tester);
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    editable.getLocalRectForCaret(editable.selection!.extent),
  );
}

/// Whether the caret is drawn whole inside the field's box, to the pixel the
/// paint snaps to.
bool _caretShows(WidgetTester tester) {
  final caret = _caret(tester);
  final box = tester.getRect(_box());
  final snap = 1 / tester.view.devicePixelRatio;
  return caret.top >= box.top - snap && caret.bottom <= box.bottom + snap;
}

void main() {
  group('the height follows the words', () {
    testWidgets('a new line travels on the spring, and one taken back half way '
        'turns round where it stands at the speed it has', (tester) async {
      final words = _words('line 1');
      await tester.pumpWidget(_app(_alone(_field(words))));
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(_height(tester), 52);
      _type(tester, _rows(3));
      await tester.pump();
      expect(_height(tester), 52, reason: 'the frame of the edit');
      var at = Duration.zero;
      var pose = (at: 52.0, speed: 0.0);
      for (var i = 0; i < 9; i++) {
        await tester.pump(_frame);
        at += _frame;
        pose = glideFrom(travelSpring, 52, 52 + 2 * _line, 0, at);
        expect(_height(tester), closeTo(pose.at, 0.05), reason: 'out $at');
      }
      _type(tester, 'line 1');
      await tester.pump();
      expect(_height(tester), closeTo(pose.at, 0.05), reason: 'the turn');
      at = Duration.zero;
      for (var i = 0; i < 20; i++) {
        await tester.pump(_frame);
        at += _frame;
        final back = glideFrom(travelSpring, pose.at, 52, pose.speed, at);
        expect(_height(tester), closeTo(back.at, 0.05), reason: 'back $at');
      }
      await tester.pumpAndSettle();
      expect(_height(tester), 52);
    });

    testWidgets('under reduced motion it stands there at once', (tester) async {
      final words = _words('line 1');
      await tester.pumpWidget(_app(_alone(_field(words)), reduce: true));
      await tester.showKeyboard(find.byType(EditableText));
      _type(tester, _rows(3));
      await tester.pump();
      expect(_height(tester), 52 + 2 * _line);
      expect(tester.hasRunningAnimations, isFalse);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('at $scale a paste past the last line, letters typed and '
          'taken away again never hide the caret for a frame', (tester) async {
        final words = _words();
        await tester.pumpWidget(_app(_alone(_field(words)), scale: scale));
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pumpAndSettle();
        final hidden = <String>[];
        Future<void> watch(String when, int frames) async {
          await tester.pump();
          for (var i = 0; i < frames; i++) {
            if (!_caretShows(tester)) hidden.add('$when, frame $i');
            await tester.pump(_frame);
          }
        }

        _type(tester, _rows(10));
        await watch('the paste', 60);
        for (var rows = 11; rows > 1; rows--) {
          _type(tester, _rows(rows));
          await watch('$rows rows', 4);
        }
        _type(tester, '');
        await watch('the clear', 60);
        expect(hidden, isEmpty);
      }, variant: TargetPlatformVariant.mobile());
    }

    testWidgets(
      'a wider place, which takes fewer lines, moves the height too',
      (tester) async {
        final words = _words(
          'the quick brown fox jumps over the lazy dog again',
        );
        Widget at(double width) => _app(
          Center(
            child: SizedBox(width: width, child: _field(words)),
          ),
        );
        await tester.pumpWidget(at(200));
        final before = _height(tester);
        await tester.pumpWidget(at(600));
        expect(_height(tester), before);
        await tester.pump(_frame);
        expect(_height(tester), inExclusiveRange(52, before));
        await tester.pumpAndSettle();
        expect(_height(tester), 52);
      },
    );

    testWidgets('a draft stands at its height from its first frame', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_alone(_field(_words(_rows(3))))));
      expect(_height(tester), 52 + 2 * _line);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('dry layout answers what the layout does, half way as well', (
      tester,
    ) async {
      final words = _words('line 1');
      await tester.pumpWidget(_app(_alone(_field(words))));
      words.text = _rows(3);
      await tester.pump();
      await tester.pump(_frame * 5);
      final box = tester.renderObject<RenderBox>(_box());
      expect(box.size.height, inExclusiveRange(52, 52 + 2 * _line));
      expect(box.getDryLayout(box.constraints), box.size);
      await tester.pumpAndSettle();
      expect(box.getDryLayout(box.constraints), box.size);
    });
  });

  group('a box that opens and closes', () {
    testWidgets('its words travel with the height, rest at their start and '
        'come back to the caret, with nothing lost', (tester) async {
      final words = _words(_rows(12));
      final focus = _node();
      Widget at({required bool open}) =>
          _app(_alone(_field(words, focus: focus, maxLines: open ? 6 : 1)));
      await tester.pumpWidget(at(open: false));
      final editable = _editable(tester);
      expect(_height(tester), 52);
      expect(_lineAt(tester, 0).center.dy, tester.getCenter(_box()).dy);

      // The longest way a line may go in one frame of 8 ms: the words have ten
      // times as far to go as the box's edge.
      Future<double> longest(int frames) async {
        var most = 0.0;
        double inBox() => _lineAt(tester, 0).top - tester.getRect(_box()).top;
        var before = inBox();
        for (var i = 0; i < frames; i++) {
          await tester.pump(_frame);
          final now = inBox();
          if ((now - before).abs() > most) most = (now - before).abs();
          before = now;
        }
        return most;
      }

      focus.requestFocus();
      await tester.pumpWidget(at(open: true));
      expect(await longest(80), lessThan(12));
      expect(_height(tester), 52 + 5 * _line);
      expect(_caretShows(tester), isTrue);
      final selection = words.selection;

      focus.unfocus();
      await tester.pumpWidget(at(open: false));
      expect(await longest(80), lessThan(12));
      expect(_height(tester), 52);
      expect(_lineAt(tester, 0).center.dy, tester.getCenter(_box()).dy);
      expect(words.text, _rows(12));
      expect(words.selection, selection);
      expect(_editable(tester), same(editable));
    });

    testWidgets('closing over a long text shows its lines until the box has '
        'passed them', (tester) async {
      final words = _words(_rows(12));
      Widget at(int lines) => _app(_alone(_field(words, maxLines: lines)));
      await tester.pumpWidget(at(6));
      await tester.pumpWidget(at(1));
      for (var i = 0; i < 6; i++) {
        await tester.pump(_frame);
        final box = tester.getRect(_box()).deflate(15);
        expect(
          _lineAt(tester, 6 * 5).bottom,
          greaterThanOrEqualTo(box.bottom - 22),
          reason: 'frame $i',
        );
        expect(_editable(tester).size.height, greaterThanOrEqualTo(box.height));
      }
      await tester.pumpAndSettle();
      expect(_editable(tester).size.height, _line);
    });

    testWidgets('a room a finger pulls open holds the field at the finger, and '
        'let go it travels home', (tester) async {
      final words = _words(_rows(3));
      Widget at(double? room) => _app(
        _alone(
          ConstrainedBox(
            constraints: BoxConstraints.tightFor(height: room),
            child: _field(words),
          ),
        ),
      );
      await tester.pumpWidget(at(null));
      for (final room in [120.0, 260.0, 410.0]) {
        await tester.pumpWidget(at(room));
        expect(_height(tester), room);
      }
      // Let go past the last line it may have, and before it.
      for (final room in [410.0, 130.0]) {
        await tester.pumpWidget(at(room));
        await tester.pumpWidget(at(null));
        expect(_height(tester), closeTo(room, 0.01));
        await tester.pump(_frame * 4);
        expect(_height(tester), inExclusiveRange(52 + 2 * _line, room - 2));
        await tester.pumpAndSettle();
        expect(_height(tester), 52 + 2 * _line);
      }
      await tester.pumpWidget(at(410));
      // The words end far above: the empty rest of the box is the field's.
      await tester.tapAt(
        tester.getRect(_box()).bottomCenter - const Offset(0, 8),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(words.selection.extentOffset, words.text.length);
      expect(_editable(tester).hasFocus, isTrue);
    });

    testWidgets('a room that shrinks as a keyboard comes scrolls the words and '
        'keeps the caret', (tester) async {
      final words = _words(_rows(6));
      final focus = _node();
      Widget at(double room) => _app(
        _alone(
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: room),
            child: _field(words, focus: focus),
          ),
        ),
      );
      await tester.pumpWidget(at(400));
      focus.requestFocus();
      await tester.pumpAndSettle();
      for (var room = 160.0; room >= 80; room -= 8) {
        await tester.pumpWidget(at(room));
        expect(_height(tester), room);
      }
      await tester.pumpAndSettle();
      expect(_caretShows(tester), isTrue);
    });
  });

  group('nothing typed is lost', () {
    testWidgets('words, selection, focus and keyboard stay while the box round '
        'them comes, goes and changes its parent', (tester) async {
      final key = GlobalKey();
      final focus = _node();
      Widget at({required bool boxed, required bool low}) {
        final field = CloudyInput(
          key: key,
          focusNode: focus,
          semanticLabel: 'Draft',
          variant: CloudyInputVariant.multiline,
          minLines: 1,
          maxLines: low ? 1 : 6,
          place: boxed ? CloudyInputPlace.alone : CloudyInputPlace.none,
          leading: boxed ? const CloudyIcon(CloudyIcons.search) : null,
          trailing: low ? const SizedBox.square(dimension: 20) : null,
        );
        return _app(
          low
              ? Row(children: [Expanded(child: field)])
              : Column(children: [field, const Text('below')]),
        );
      }

      await tester.pumpWidget(at(boxed: true, low: true));
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: _rows(3),
          selection: const TextSelection(baseOffset: 2, extentOffset: 9),
        ),
      );
      await tester.pump();
      for (final (boxed, low) in [
        (false, true),
        (false, false),
        (true, false),
        (true, true),
      ]) {
        await tester.pumpWidget(at(boxed: boxed, low: low));
        await tester.pump(_frame * 3);
        final now = tester.widget<EditableText>(find.byType(EditableText));
        expect(now.controller.value.text, _rows(3));
        expect(
          now.controller.selection,
          const TextSelection(baseOffset: 2, extentOffset: 9),
        );
        expect(focus.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
      }
    });

    testWidgets('a controller taken away leaves the words, and a focus node '
        'swapped passes the focus on', (tester) async {
      final words = _words('a draft');
      final first = _node();
      final second = _node();
      await tester.pumpWidget(_app(_alone(_field(words, focus: first))));
      first.requestFocus();
      await tester.pump();
      await tester.pumpWidget(_app(_alone(_field(words, focus: second))));
      await tester.pump();
      expect(second.hasFocus, isTrue);
      await tester.pumpWidget(
        _app(
          _alone(
            CloudyInput(
              focusNode: second,
              semanticLabel: 'Draft',
              variant: CloudyInputVariant.multiline,
              minLines: 1,
              maxLines: 6,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('a draft'), findsOneWidget);
      expect(second.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });
  });

  group('in a list', () {
    const row = 40.0;
    Widget list(
      Widget field, {
      required ScrollController scroll,
      int before = 0,
      bool reverse = false,
    }) => _app(
      ListView(
        controller: scroll,
        reverse: reverse,
        children: [
          for (var i = 0; i < before; i++)
            SizedBox(height: row, child: Text('before $i')),
          field,
          for (var i = 0; i < 60; i++)
            SizedBox(height: row, child: Text('row $i')),
        ],
      ),
    );

    ScrollController controller([double at = 0]) {
      final scroll = ScrollController(initialScrollOffset: at);
      addTearDown(scroll.dispose);
      return scroll;
    }

    for (final reverse in [false, true]) {
      testWidgets('a row under the finger stays there while the field over it '
          'grows and shrinks${reverse ? ', in a list from its end' : ''}', (
        tester,
      ) async {
        final words = _words('line 1');
        await tester.pumpWidget(
          list(_field(words), scroll: controller(), reverse: reverse),
        );
        final held = find.text('row 6');
        final start = tester.getCenter(held);
        final finger = await tester.startGesture(start);
        final way = reverse ? 1.0 : -1.0;
        var at = start;
        Future<void> move() async {
          at += Offset(0, way);
          await finger.moveBy(Offset(0, way));
          await tester.pump(_frame);
        }

        for (var i = 0; i < 30; i++) {
          await move();
        }
        // The slop a drag swallows before it begins.
        final grip = tester.getCenter(held).dy - at.dy;
        for (final rows in [5, 2]) {
          words.text = _rows(rows);
          for (var i = 0; i < 12; i++) {
            await move();
            expect(
              tester.getCenter(held).dy - at.dy,
              closeTo(grip, 0.01),
              reason: '$rows rows, frame $i',
            );
          }
        }
        await finger.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('a fling goes on through a field that grows over it', (
      tester,
    ) async {
      Future<List<double>> run({required bool grows}) async {
        final words = _words('line 1');
        await tester.pumpWidget(
          list(_field(words), scroll: controller(), before: 1),
        );
        await tester.fling(find.text('row 8'), const Offset(0, -60), 900);
        await tester.pump();
        final steps = <double>[];
        var before = tester.getCenter(find.text('row 11')).dy;
        if (grows) words.text = _rows(6);
        for (var i = 0; i < 40; i++) {
          await tester.pump(_frame);
          final now = tester.getCenter(find.text('row 11')).dy;
          steps.add(now - before);
          before = now;
        }
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
        return steps;
      }

      final still = await run(grows: false);
      final grown = await run(grows: true);
      for (var i = 1; i < still.length; i++) {
        expect(grown[i], closeTo(still[i], 0.6), reason: 'frame $i');
      }
    });

    testWidgets('a reader who has scrolled past the field sees nothing move', (
      tester,
    ) async {
      final words = _words('line 1');
      final scroll = controller();
      await tester.pumpWidget(list(_field(words), scroll: scroll));
      scroll.jumpTo(80);
      await tester.pump();
      final row = tester.getCenter(find.text('row 9')).dy;
      words.text = _rows(6);
      for (var i = 0; i < 60; i++) {
        await tester.pump(_frame);
        expect(
          tester.getCenter(find.text('row 9')).dy,
          closeTo(row, 0.01),
          reason: 'frame $i',
        );
      }
    });

    testWidgets('typing at the lower edge scrolls the list along with the '
        'height, steadily, by the padding the app asks for', (tester) async {
      final words = _words('line 1');
      final scroll = controller();
      await tester.pumpWidget(
        list(
          _field(
            words,
            maxLines: null,
            scrollPadding: const EdgeInsets.all(70),
          ),
          scroll: scroll,
          before: 11,
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(600 - _caret(tester).bottom, greaterThanOrEqualTo(69));
      _type(tester, _rows(6));
      await tester.pump();
      var before = scroll.offset;
      var most = 0.0;
      for (var i = 0; i < 100; i++) {
        await tester.pump(_frame);
        final step = scroll.offset - before;
        expect(step, greaterThanOrEqualTo(-0.01), reason: 'frame $i');
        if (step > most) most = step;
        before = scroll.offset;
        expect(_caret(tester).bottom, lessThan(600), reason: 'frame $i');
      }
      // The height itself goes at most 8 px in such a frame.
      expect(most, lessThan(12));
      expect(600 - _caret(tester).bottom, greaterThanOrEqualTo(69));
    });
  });

  testWidgets('a frame of the growth builds nothing and lays the field out '
      'once', (tester) async {
    final words = _words('line 1');
    await tester.pumpWidget(_app(_alone(_field(words))));
    await tester.showKeyboard(find.byType(EditableText));
    await tester.pumpAndSettle();
    _type(tester, _rows(4));
    await tester.pump();
    var builds = 0;
    debugOnRebuildDirtyWidget = (_, _) => builds++;
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final field = _editable(tester).size;
    for (var i = 0; i < 10; i++) {
      await tester.pump(_frame);
      expect(_editable(tester).size, field, reason: 'frame $i');
    }
    debugOnRebuildDirtyWidget = null;
    expect(builds, 0);
  });
}
