// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The typing row's band: a settings row whose text field holds the keyboard
// focus lights a lighter band behind its whole width, surface2 in dark and
// the page's bg in light, 12 in from every edge of the card it faces (the
// row's sides, the card's top and bottom on its edge rows, line to line in a
// middle row) and never under 46 tall, its corner the card's minus 12 (8). It
// fades in and out on the tint clock, which reduced motion keeps, and moves
// nothing. Every band is read off the painted pixels.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/glass_native.dart';
import 'helpers/oklab.dart';
import 'helpers/os_flags.dart';

const ValueKey<String> _boundary = ValueKey('bandScene');
const _gap = 8.0;

final Finder _surface = find.byKey(const ValueKey('cloudySettingSurface'));
final Finder _card = find.byType(CloudySettingsCard);

void _noop(bool value) {}

void _noPick(String value) {}

void _noSlide(double value) {}

/// The rows' card on its page ground at [width], in [platform]'s theme.
Widget _scene(
  Widget card, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.macOS,
  TextDirection direction = TextDirection.ltr,
  double width = 480,
  double scale = 1,
  bool reduce = false,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  home: Builder(
    builder: (context) {
      final p = CloudyTokens.of(context).palette;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: reduce || MediaQuery.of(context).disableAnimations,
        ),
        child: Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: _boundary,
              child: Material(
                color: p.bg,
                child: Padding(
                  padding: const EdgeInsets.all(_gap),
                  child: SizedBox(width: width, child: card),
                ),
              ),
            ),
          ),
        ),
      );
    },
  ),
);

/// Sets the view to [width] x 852 logical pixels for the rest of the test.
void _window(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// The painted RGBA of the scene, in logical pixels from its top left.
Future<(ByteData, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final width = boundary.size.width.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, width);
}

Color _at(ByteData bytes, int width, Offset at) {
  final i = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

int _distance(Color a, Color b) {
  int ch(double v) => (v * 255).round();
  return [
    (ch(a.r) - ch(b.r)).abs(),
    (ch(a.g) - ch(b.g)).abs(),
    (ch(a.b) - ch(b.b)).abs(),
  ].reduce((x, y) => x > y ? x : y);
}

void _expectColour(Color got, Color want, String reason, {int levels = 0}) {
  expect(
    _distance(got, want),
    lessThanOrEqualTo(levels),
    reason: '$reason: painted $got, want $want',
  );
}

/// Row [index]'s surface in the scene's own pixels.
Rect _surfaceRect(WidgetTester tester, int index) {
  final origin = tester.getTopLeft(find.byKey(_boundary));
  return tester.getRect(_surface.at(index)).shift(-origin);
}

CloudyPalette _palette(WidgetTester tester) =>
    CloudyTokens.of(tester.element(_card)).palette;

/// Focus changes land a frame late: two frames, then the tint clock, settle
/// the band.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(CloudyMotion.tint);
  await tester.pump(const Duration(milliseconds: 16));
}

/// The fill of a lit band in a theme of [dark] brightness: surface2 in dark,
/// the page's bg in light.
Color _bandFill(CloudyPalette p, {required bool dark}) =>
    dark ? p.surface2 : p.bg;

/// The vertical span of the band on a surface at [surface]: 12 in from the
/// top or bottom edge the row faces, line to line otherwise, and never under
/// 46 tall: where that leaves less, the band keeps 46, the gap goes to the
/// edge the row faces (shared when it faces both), and the band still meets
/// every row line it faces.
({double top, double bottom}) _bandSpan(
  Rect surface, {
  required bool facesTop,
  required bool facesBottom,
}) {
  final topInset = facesTop ? 12.0 : 0.0;
  final bottomInset = facesBottom ? 12.0 : 0.0;
  final available = surface.height - topInset - bottomInset;
  if (available >= 46) {
    return (top: surface.top + topInset, bottom: surface.bottom - bottomInset);
  }
  final height = surface.height < 46 ? surface.height : 46.0;
  final spare = surface.height - height;
  final above = facesTop == facesBottom ? spare / 2 : (facesTop ? spare : 0.0);
  return (top: surface.top + above, bottom: surface.top + above + height);
}

/// Row [index] shows the band when [lit], or the card's ground where the
/// band would be: 12 in from each side and from the card edges the row
/// faces (a header and a footer count as those edges), line to line
/// otherwise, at least 46 tall, its corners rounded at 8 and cut by nothing,
/// its fill surface2 in dark and bg in light.
Future<void> _expectBand(
  WidgetTester tester,
  int index, {
  required bool lit,
  String reason = '',
}) async {
  final p = _palette(tester);
  final dark = Theme.of(tester.element(_card)).brightness == Brightness.dark;
  final (bytes, width) = await _pixels(tester);
  final origin = tester.getTopLeft(find.byKey(_boundary));
  final s = _surfaceRect(tester, index);
  final element = _surface.at(index).evaluate().single;
  final cardFinder = find.ancestor(
    of: find.byElementPredicate((e) => e == element),
    matching: _card,
  );
  final rowsInCard = find
      .descendant(of: cardFinder, matching: _surface)
      .evaluate()
      .toList();
  final position = rowsInCard.indexOf(element);
  final facesTop = position == 0;
  final facesBottom = position == rowsInCard.length - 1;
  final span = _bandSpan(s, facesTop: facesTop, facesBottom: facesBottom);
  Color at(double x, double y) => _at(bytes, width, Offset(x, y));
  final band = lit ? _bandFill(p, dark: dark) : p.surface1;
  final why = '$reason row $index';
  final y = (span.top + span.bottom) / 2;
  // The sides: 12 in from the card's edges, the card's ground outside.
  _expectColour(at(s.left + 12.5, y), band, '$why leading inside');
  _expectColour(at(s.left + 11.5, y), p.surface1, '$why leading outside');
  _expectColour(at(s.right - 12.5, y), band, '$why trailing inside');
  _expectColour(at(s.right - 11.5, y), p.surface1, '$why trailing outside');
  // The top and bottom edges: 12 in from the card edge the row faces, the
  // surface whole from one line to the next; a grown band leaves the card's
  // ground above and below it. Read on the first and last pixel rows each
  // edge covers whole.
  final top = span.top.ceil() + 0.5;
  final bottom = span.bottom.floor() - 0.5;
  expect(top - span.top, lessThan(1.5), reason: '$why top pixel');
  expect(span.bottom - bottom, lessThan(1.5), reason: '$why bottom pixel');
  // A probe over the row's own field (its box and its 3px halo) reads the
  // field, not the band: that probe point is skipped.
  final rowFinder = find.ancestor(
    of: find.byElementPredicate((e) => e == element),
    matching: find.byType(CloudySettingRow),
  );
  final fields = [
    for (final e
        in find
            .descendant(
              of: rowFinder,
              matching: find.byWidgetPredicate(
                (w) => w is CloudyInput || w is CloudyCodeField,
              ),
            )
            .evaluate())
      tester.getRect(find.byElementPredicate((x) => x == e)).shift(-origin),
  ];
  bool overField(double x, double yy) => fields.any(
    (f) =>
        x > f.left - 4 &&
        x < f.right + 4 &&
        yy > f.top - 4 &&
        yy < f.bottom + 4,
  );
  for (final x in [s.left + 24.5, s.right - 24.5]) {
    if (span.top > s.top + 0.5) {
      final yy = span.top.floor() - 0.5;
      if (!overField(x, yy)) {
        _expectColour(at(x, yy), p.surface1, '$why above the band');
      }
    }
    if (!overField(x, top)) {
      _expectColour(at(x, top), band, '$why band top');
    }
    if (!overField(x, bottom)) {
      _expectColour(at(x, bottom), band, '$why band bottom');
    }
    if (span.bottom < s.bottom - 0.5) {
      final yy = span.bottom.ceil() + 0.5;
      if (!overField(x, yy)) {
        _expectColour(at(x, yy), p.surface1, '$why below the band');
      }
    }
  }
  // The corners: inside an 8 corner, short of a 12 one's curve; the card's
  // own corner cuts none of them.
  for (final (x, yy) in [
    (s.left + 15.5, span.top + 3.5),
    (s.right - 15.5, span.top + 3.5),
    (s.left + 15.5, span.bottom - 3.5),
    (s.right - 15.5, span.bottom - 3.5),
  ]) {
    _expectColour(at(x, yy), band, '$why corner');
  }
  // Outside an 8 corner's curve, inside a 7 one's: the corner is 8.
  for (final (x, yy) in [
    (s.left + 12.5, span.top + 3.5),
    (s.right - 12.5, span.top + 3.5),
    (s.left + 12.5, span.bottom - 3.5),
    (s.right - 12.5, span.bottom - 3.5),
  ]) {
    _expectColour(at(x, yy), p.surface1, '$why corner outside');
  }
  // The row lines above and below meet the band and are not painted over,
  // read where they cover a pixel row whole.
  if (!facesTop && span.top == s.top && s.top == s.top.roundToDouble()) {
    _expectColour(
      at(s.left + 24.5, s.top - 0.5),
      p.lineSoft,
      '$why line above',
    );
  }
  if (!facesBottom &&
      span.bottom == s.bottom &&
      s.bottom == s.bottom.roundToDouble()) {
    _expectColour(
      at(s.left + 24.5, s.bottom + 0.5),
      p.lineSoft,
      '$why line below',
    );
  }
}

/// Whether row [index]'s band is lit, off the pixel 12.5 in at its middle.
Future<Color> _bandPixel(WidgetTester tester, int index) async {
  final (bytes, width) = await _pixels(tester);
  final s = _surfaceRect(tester, index);
  return _at(bytes, width, Offset(s.left + 12.5, s.center.dy));
}

CloudySettingRow _switchRow(String label) => CloudySettingRow(
  label: label,
  description: 'Add workers when queue depth passes 100.',
  value: true,
  onChanged: _noop,
);

CloudySettingRow _fieldRow(
  String label,
  Widget control, {
  String? description = 'Hard cap for the worker pool.',
  bool enabled = true,
}) => CloudySettingRow(
  label: label,
  description: description,
  control: control,
  enabled: enabled,
);

class _AppStateless extends StatelessWidget {
  /// Constructs an app widget around [child].
  // ignore: unnecessary_type_name_in_constructor
  const _AppStateless({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class _AppStateful extends StatefulWidget {
  /// Constructs an app widget with state around [child].
  // ignore: unnecessary_type_name_in_constructor
  const _AppStateful({required this.child});

  final Widget child;

  @override
  State<_AppStateful> createState() => _AppStatefulState();
}

class _AppStatefulState extends State<_AppStateful> {
  @override
  Widget build(BuildContext context) => widget.child;
}

/// Each text field a row holds, bare or inside a wrapper kind an app puts
/// around it, built on the focus node it is given.
List<(String, Widget Function(FocusNode node))> _fields() => [
  ('input', (node) => CloudyInput(focusNode: node, placeholder: 'Limit')),
  (
    'composer',
    (node) => CloudyInput(
      focusNode: node,
      variant: CloudyInputVariant.multiline,
      minLines: 1,
      maxLines: 4,
      placeholder: 'Message',
    ),
  ),
  (
    'code field',
    (node) =>
        CloudyCodeField(length: 6, focusNode: node, semanticLabel: 'Code'),
  ),
  (
    'input in a fixed box',
    (node) => SizedBox(width: 200, child: CloudyInput(focusNode: node)),
  ),
  (
    'input in padding',
    (node) => Padding(
      padding: const EdgeInsets.all(2),
      child: CloudyInput(focusNode: node),
    ),
  ),
  ('input in an align', (node) => Align(child: CloudyInput(focusNode: node))),
  (
    "input in an app's stateless widget",
    (node) => _AppStateless(child: CloudyInput(focusNode: node)),
  ),
  (
    "input in an app's stateful widget",
    (node) => _AppStateful(child: CloudyInput(focusNode: node)),
  ),
  (
    'input in a layout builder',
    (node) => LayoutBuilder(
      builder: (context, constraints) => CloudyInput(focusNode: node),
    ),
  ),
  (
    'code field nested in two wrappers',
    (node) => _AppStateless(
      child: Padding(
        padding: EdgeInsets.zero,
        child: CloudyCodeField(
          length: 6,
          focusNode: node,
          semanticLabel: 'Code',
        ),
      ),
    ),
  ),
];

/// The platforms and windows a field row meets: a desktop window where the
/// field sits beside its text, and a phone where it stacks.
const _platforms = <(String, TargetPlatform, double)>[
  ('macOS 900', TargetPlatform.macOS, 900),
  ('windows 900', TargetPlatform.windows, 900),
  ('linux 900', TargetPlatform.linux, 900),
  ('android 393', TargetPlatform.android, 393),
  ('iOS 393', TargetPlatform.iOS, 393),
];

void main() {
  group('a field row lights the band while its field holds focus', () {
    for (final (where, platform, window) in _platforms) {
      for (final (kind, build) in _fields()) {
        testWidgets('$kind, $where', (tester) async {
          _window(tester, window);
          final node = FocusNode();
          addTearDown(node.dispose);
          await tester.pumpWidget(
            _scene(
              CloudySettingsCard(
                rows: [
                  _switchRow('Auto-scale instances'),
                  _fieldRow('Instance limit', build(node)),
                  _switchRow('Telemetry'),
                ],
              ),
              platform: platform,
              width: window - 2 * _gap,
            ),
          );
          await _expectBand(tester, 1, lit: false, reason: 'at rest');
          node.requestFocus();
          await _settle(tester);
          await _expectBand(tester, 1, lit: true, reason: 'focused');
          await _expectBand(tester, 0, lit: false, reason: 'focused');
          await _expectBand(tester, 2, lit: false, reason: 'focused');
          node.unfocus();
          await _settle(tester);
          await _expectBand(tester, 1, lit: false, reason: 'blurred');
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group("on iOS with Apple's controls", () {
    setUp(CloudyGlassSupport.debugReset);
    tearDown(CloudyGlassSupport.debugReset);

    testWidgets('a field row, ours there too, lights the band beside a '
        'native switch row', (tester) async {
      GlassNative(tester).install();
      _window(tester, 393);
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _scene(
          CloudySettingsCard(
            rows: [
              _switchRow('Auto-scale instances'),
              _fieldRow('Instance limit', CloudyInput(focusNode: node)),
            ],
          ),
          platform: TargetPlatform.iOS,
          width: 393 - 2 * _gap,
        ),
      );
      await tester.pump();
      node.requestFocus();
      await _settle(tester);
      await _expectBand(tester, 1, lit: true, reason: 'glass');
      await _expectBand(tester, 0, lit: false, reason: 'glass');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  testWidgets('the lines above and below meet the lit band and stay drawn', (
    tester,
  ) async {
    _window(tester, 900);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _scene(
        CloudySettingsCard(
          rows: [
            _switchRow('Auto-scale instances'),
            _fieldRow('Instance limit', CloudyInput(focusNode: node)),
            _switchRow('Telemetry'),
          ],
        ),
      ),
    );
    node.requestFocus();
    await _settle(tester);
    final p = _palette(tester);
    final (bytes, width) = await _pixels(tester);
    final s = _surfaceRect(tester, 1);
    // Whole pixels here, so each line owns its pixel row.
    expect(s.top, s.top.roundToDouble());
    expect(s.bottom, s.bottom.roundToDouble());
    for (final x in [s.left + 24.5, s.center.dx, s.right - 24.5]) {
      _expectColour(
        _at(bytes, width, Offset(x, s.top - 0.5)),
        p.lineSoft,
        'above',
      );
      _expectColour(
        _at(bytes, width, Offset(x, s.top + 0.5)),
        p.surface2,
        'top',
      );
      _expectColour(
        _at(bytes, width, Offset(x, s.bottom - 0.5)),
        p.surface2,
        'bottom',
      );
      _expectColour(
        _at(bytes, width, Offset(x, s.bottom + 0.5)),
        p.lineSoft,
        'below',
      );
    }
  });

  testWidgets('a tap on the field lights the band and a mouse tap outside '
      'drops it', (tester) async {
    _window(tester, 900);
    await tester.pumpWidget(
      _scene(
        CloudySettingsCard(
          rows: [
            _switchRow('Auto-scale instances'),
            _fieldRow('Instance limit', const CloudyInput(placeholder: 'Max')),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(CloudyInput), kind: PointerDeviceKind.mouse);
    await _settle(tester);
    await _expectBand(tester, 1, lit: true, reason: 'tapped');
    await tester.tapAt(const Offset(850, 700), kind: PointerDeviceKind.mouse);
    await _settle(tester);
    await _expectBand(tester, 1, lit: false, reason: 'tapped outside');
  });

  testWidgets('a lit row that reshapes keeps its field focused and its band '
      'lit on every frame', (tester) async {
    _window(tester, 900);
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget scene() => _scene(
      CloudySettingsCard(
        rows: [
          _switchRow('Auto-scale instances'),
          _fieldRow('Instance limit', CloudyInput(focusNode: node)),
        ],
      ),
      platform: TargetPlatform.android,
      width: 377,
    );
    await tester.pumpWidget(scene());
    node.requestFocus();
    await _settle(tester);
    final p = _palette(tester);
    final beside = tester.getRect(find.byType(CloudyInput));
    _expectColour(await _bandPixel(tester, 1), p.surface2, 'beside');
    // Under 768 the field row stacks: the field moves under its text.
    _window(tester, 393);
    await tester.pumpWidget(scene());
    expect(tester.getRect(find.byType(CloudyInput)), isNot(beside));
    for (var frame = 0; frame < 4; frame++) {
      _expectColour(
        await _bandPixel(tester, 1),
        p.surface2,
        'frame $frame after the reshape',
      );
      expect(node.hasFocus, isTrue);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finger on a phone field lights the band', (tester) async {
    _window(tester, 393);
    await tester.pumpWidget(
      _scene(
        CloudySettingsCard(
          rows: [
            _switchRow('Auto-scale instances'),
            _fieldRow('Instance limit', const CloudyInput(placeholder: 'Max')),
          ],
        ),
        platform: TargetPlatform.android,
        width: 393 - 2 * _gap,
      ),
    );
    await tester.tap(find.byType(CloudyInput));
    await _settle(tester);
    await _expectBand(tester, 1, lit: true, reason: 'touched');
    await _expectBand(tester, 0, lit: false, reason: 'touched');
  });

  testWidgets('Tab through a card lights only the field row, and only while '
      'the field holds focus: a switch, a select, a button and a slider row '
      'show none', (tester) async {
    _window(tester, 900);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _scene(
        CloudySettingsCard(
          rows: [
            _fieldRow('Instance limit', CloudyInput(focusNode: node)),
            _switchRow('Auto-scale instances'),
            const CloudySettingRow(
              label: 'Default region',
              control: CloudySelect<String>(
                value: 'a',
                options: [
                  CloudySelectOption(value: 'a', label: 'eu-west-2'),
                  CloudySelectOption(value: 'b', label: 'us-east-1'),
                ],
                onChanged: _noPick,
              ),
            ),
            CloudySettingRow(
              label: 'Backup',
              control: CloudyButton(label: 'Export', onPressed: () {}),
            ),
            const CloudySettingRow(
              label: 'Volume',
              slider: CloudySlider(value: 40, onChanged: _noSlide),
            ),
          ],
        ),
      ),
    );
    final rows = find.byType(CloudySettingRow);
    int focusedRow() {
      final focus = FocusManager.instance.primaryFocus!.rect.center;
      for (var i = 0; i < 5; i++) {
        if (tester.getRect(rows.at(i)).contains(focus)) return i;
      }
      return -1;
    }

    final p = _palette(tester);
    final visited = <int>{};
    node.requestFocus();
    await _settle(tester);
    for (var step = 0; step < 7; step++) {
      final row = focusedRow();
      visited.add(row);
      for (var i = 0; i < 5; i++) {
        _expectColour(
          await _bandPixel(tester, i),
          node.hasFocus && i == 0 ? p.surface2 : p.surface1,
          'step $step, focus in row $row, row $i',
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await _settle(tester);
    }
    expect(visited, containsAll(<int>[0, 1, 2, 3, 4]));
    // Back from the switch row to the field row.
    node.requestFocus();
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await _settle(tester);
    expect(focusedRow(), 1);
    _expectColour(await _bandPixel(tester, 0), p.surface1, 'left for switch');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await _settle(tester);
    expect(node.hasFocus, isTrue);
    _expectColour(await _bandPixel(tester, 0), p.surface2, 'back by Tab');
  });

  group('the band fades on the tint clock', () {
    Color mid(CloudyPalette p, {required bool lighting}) {
      final t = CloudyMotion.standard.transform(0.5);
      final off = p.surface2.withValues(alpha: 0);
      final colour = lighting
          ? oklabLerp(off, p.surface2, t, palette: p)
          : oklabLerp(p.surface2, off, t, palette: p);
      return Color.alphaBlend(colour, p.surface1);
    }

    final half = Duration(microseconds: CloudyMotion.tint.inMicroseconds ~/ 2);

    for (final (motion, setUpMotion, reduce)
        in <(String, void Function(WidgetTester), bool)>[
          ('full motion', (_) {}, false),
          ('reduced motion', (_) {}, true),
          (
            'iOS Reduce Motion',
            (tester) {
              tester.platformDispatcher.accessibilityFeaturesTestValue =
                  const FakeAccessibilityFeatures(reduceMotion: true);
              addTearDown(
                tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
              );
            },
            false,
          ),
          ('reduced motion with the OS flag', osRemoveAnimations, true),
        ]) {
      testWidgets('in and out, focus moving row to row, nothing moving: '
          '$motion', (tester) async {
        setUpMotion(tester);
        _window(tester, 900);
        final a = FocusNode();
        final b = FocusNode();
        addTearDown(a.dispose);
        addTearDown(b.dispose);
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _fieldRow('Instance limit', CloudyInput(focusNode: a)),
                _fieldRow('Warm pool', CloudyInput(focusNode: b)),
                _switchRow('Telemetry'),
              ],
            ),
            reduce: reduce,
          ),
        );
        final p = _palette(tester);
        final boxes = find.descendant(
          of: _card,
          matching: find.byWidgetPredicate(
            (w) =>
                w is RichText ||
                w is CloudyInput ||
                w is CloudySettingRow ||
                w is EditableText,
          ),
        );
        List<Rect> rects() => [
          for (final e in boxes.evaluate())
            tester.getRect(find.byElementPredicate((x) => x == e)),
        ];
        final rest = rects();

        a.requestFocus();
        await tester.pump();
        await tester.pump();
        _expectColour(await _bandPixel(tester, 0), p.surface1, 'start frame');
        await tester.pump(half);
        _expectColour(
          await _bandPixel(tester, 0),
          mid(p, lighting: true),
          'lighting mid',
          levels: 2,
        );
        expect(rects(), rest, reason: 'mid fade in');
        await _settle(tester);
        _expectColour(await _bandPixel(tester, 0), p.surface2, 'lit');
        expect(rects(), rest, reason: 'lit');

        b.requestFocus();
        await tester.pump();
        await tester.pump();
        _expectColour(await _bandPixel(tester, 0), p.surface2, 'a at start');
        _expectColour(await _bandPixel(tester, 1), p.surface1, 'b at start');
        await tester.pump(half);
        _expectColour(
          await _bandPixel(tester, 0),
          mid(p, lighting: false),
          'a fading out',
          levels: 2,
        );
        _expectColour(
          await _bandPixel(tester, 1),
          mid(p, lighting: true),
          'b fading in',
          levels: 2,
        );
        expect(rects(), rest, reason: 'row to row');
        await _settle(tester);
        _expectColour(await _bandPixel(tester, 0), p.surface1, 'a out');
        _expectColour(await _bandPixel(tester, 1), p.surface2, 'b lit');

        b.unfocus();
        await tester.pump();
        await tester.pump();
        await tester.pump(half);
        _expectColour(
          await _bandPixel(tester, 1),
          mid(p, lighting: false),
          'b fading out',
          levels: 2,
        );
        await _settle(tester);
        _expectColour(await _bandPixel(tester, 1), p.surface1, 'b out');
        expect(rects(), rest, reason: 'after');
      });
    }
  });

  testWidgets("a hovered row's fill gives way to the band while its field "
      'holds focus, and comes back after', (tester) async {
    _window(tester, 900);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _scene(
        CloudySettingsCard(
          rows: [
            _switchRow('Auto-scale instances'),
            _fieldRow('Instance limit', CloudyInput(focusNode: node)),
          ],
        ),
      ),
    );
    final p = _palette(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('Instance limit')),
    );
    addTearDown(mouse.removePointer);
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    Future<Color> edge() async {
      final (bytes, width) = await _pixels(tester);
      final s = _surfaceRect(tester, 1);
      return _at(bytes, width, Offset(s.left + 5.5, s.center.dy));
    }

    _expectColour(await edge(), p.surface2, 'hovered');
    node.requestFocus();
    await _settle(tester);
    _expectColour(await edge(), p.surface1, 'hover gave way');
    await _expectBand(tester, 1, lit: true, reason: 'hovered and focused');
    node.unfocus();
    await _settle(tester);
    _expectColour(await edge(), p.surface2, 'hovered again');
  });

  for (final brightness in Brightness.values) {
    testWidgets('while a band is lit every other row keeps its hover '
        '(${brightness.name}), and the lit row takes its hover back after '
        'focus leaves', (tester) async {
      _window(tester, 900);
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _scene(
          CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Region',
                control: CloudyButton(label: 'Pick', onPressed: () {}),
              ),
              _fieldRow('Instance limit', CloudyInput(focusNode: node)),
              _switchRow('Telemetry'),
            ],
          ),
          brightness: brightness,
        ),
      );
      final p = _palette(tester);
      final band = _bandFill(p, dark: brightness == Brightness.dark);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('Region')));
      addTearDown(mouse.removePointer);
      await _settle(tester);
      Future<Color> edge(int index) async {
        final (bytes, width) = await _pixels(tester);
        final s = _surfaceRect(tester, index);
        return _at(bytes, width, Offset(s.left + 5.5, s.center.dy));
      }

      node.requestFocus();
      await _settle(tester);
      _expectColour(await edge(0), p.surface2, 'sibling hovered');
      _expectColour(await edge(2), p.surface1, 'switch row not hovered');
      _expectColour(await _bandPixel(tester, 1), band, 'band lit');
      await mouse.moveTo(tester.getCenter(find.text('Telemetry')));
      await _settle(tester);
      _expectColour(await edge(0), p.surface1, 'row 0 left');
      _expectColour(await edge(2), p.surface2, 'switch hovered');
      _expectColour(await _bandPixel(tester, 1), band, 'band lit');
      await mouse.moveTo(tester.getCenter(find.text('Instance limit')));
      await _settle(tester);
      _expectColour(await edge(1), p.surface1, 'lit row hover gave way');
      _expectColour(await edge(2), p.surface1, 'switch left');
      _expectColour(await _bandPixel(tester, 1), band, 'band lit');
      node.unfocus();
      await _settle(tester);
      _expectColour(await edge(1), p.surface2, 'hover back after blur');
      await mouse.moveTo(tester.getCenter(find.text('Telemetry')));
      await _settle(tester);
      _expectColour(await edge(1), p.surface1, 'row 1 not hovered');
      _expectColour(await _bandPixel(tester, 1), p.surface1, 'band out');
      _expectColour(await edge(2), p.surface2, 'sibling hovered after blur');
      node.requestFocus();
      await _settle(tester);
      _expectColour(await _bandPixel(tester, 1), band, 'band lit');
      _expectColour(await edge(2), p.surface2, 'sibling keeps its hover');
      await mouse.moveTo(tester.getCenter(find.text('Region')));
      await _settle(tester);
      _expectColour(await edge(0), p.surface2, 'sibling hovered again');
      _expectColour(await _bandPixel(tester, 1), band, 'band still lit');
    });
  }

  testWidgets('a row whose field becomes a button while focused drops the '
      'band', (tester) async {
    _window(tester, 900);
    final node = FocusNode();
    addTearDown(node.dispose);
    var field = true;
    late StateSetter swap;
    await tester.pumpWidget(
      _scene(
        StatefulBuilder(
          builder: (context, setState) {
            swap = setState;
            return CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'Instance limit',
                  field
                      ? CloudyInput(focusNode: node)
                      : CloudyButton(label: 'Set', onPressed: () {}),
                ),
              ],
            );
          },
        ),
      ),
    );
    node.requestFocus();
    await _settle(tester);
    await _expectBand(tester, 1, lit: true, reason: 'field');
    swap(() => field = false);
    await _settle(tester);
    await _expectBand(tester, 1, lit: false, reason: 'button');
    expect(tester.takeException(), isNull);
  });

  for (final (kind, build) in <(String, Widget Function(FocusNode node))>[
    ('input', (node) => CloudyInput(focusNode: node)),
    (
      'code field',
      (node) =>
          CloudyCodeField(length: 6, focusNode: node, semanticLabel: 'Code'),
    ),
  ]) {
    testWidgets('a lit $kind given another focus node follows the new node', (
      tester,
    ) async {
      _window(tester, 900);
      final a = FocusNode();
      final b = FocusNode();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      var node = a;
      late StateSetter swap;
      await tester.pumpWidget(
        _scene(
          StatefulBuilder(
            builder: (context, setState) {
              swap = setState;
              return CloudySettingsCard(
                rows: [
                  _switchRow('Auto-scale instances'),
                  _fieldRow('Instance limit', build(node)),
                ],
              );
            },
          ),
        ),
      );
      a.requestFocus();
      await _settle(tester);
      await _expectBand(tester, 1, lit: true, reason: 'node a');
      swap(() => node = b);
      await _settle(tester);
      expect(a.hasFocus || b.hasFocus, isFalse);
      await _expectBand(tester, 1, lit: false, reason: 'node b, unfocused');
      b.requestFocus();
      await _settle(tester);
      await _expectBand(tester, 1, lit: true, reason: 'node b, focused');
    });
  }

  testWidgets('a disabled row with a disabled field takes no focus and shows '
      'no band', (tester) async {
    _window(tester, 900);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _scene(
        CloudySettingsCard(
          rows: [
            _fieldRow(
              'Instance limit',
              CloudyInput(focusNode: node, enabled: false),
              enabled: false,
            ),
          ],
        ),
      ),
    );
    node.requestFocus();
    await tester.tap(find.byType(CloudyInput), kind: PointerDeviceKind.mouse);
    await _settle(tester);
    expect(node.hasFocus, isFalse);
    await _expectBand(tester, 0, lit: false, reason: 'disabled');
  });

  group('the band keeps 46 tall where 12 in leaves less', () {
    for (final (shape, count, at, above, below) in [
      ('a one-row card', 1, 0, 5.0, 5.0),
      ('the first row of two', 2, 0, 10.0, 0.0),
      ('the last row of two', 2, 1, 0.0, 10.0),
    ]) {
      testWidgets('$shape: 56 tall, $above above and $below below, 46 band', (
        tester,
      ) async {
        _window(tester, 900);
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                for (var i = 0; i < count; i++)
                  if (i == at)
                    _fieldRow('Instance limit', CloudyInput(focusNode: node))
                  else
                    _switchRow('Telemetry'),
              ],
            ),
            platform: TargetPlatform.android,
            width: 900 - 2 * _gap,
          ),
        );
        node.requestFocus();
        await _settle(tester);
        final s = _surfaceRect(tester, at);
        expect(s.height, 56, reason: 'fixture height');
        await _expectBand(tester, at, lit: true, reason: 'grown');
        final p = _palette(tester);
        final (bytes, width) = await _pixels(tester);
        // Clear of the field beside the text, its halo included.
        for (final x in [s.left + 24.5, s.right - 200.5]) {
          if (above > 0) {
            _expectColour(
              _at(bytes, width, Offset(x, s.top + above - 0.5)),
              p.surface1,
              'above the band',
            );
          }
          _expectColour(
            _at(bytes, width, Offset(x, s.top + above + 0.5)),
            p.surface2,
            'band top',
          );
          _expectColour(
            _at(bytes, width, Offset(x, s.bottom - below - 0.5)),
            p.surface2,
            'band bottom',
          );
          if (below > 0) {
            _expectColour(
              _at(bytes, width, Offset(x, s.bottom - below + 0.5)),
              p.surface1,
              'below the band',
            );
          }
        }
      });
    }
  });

  group('a header and a footer count as the card edges the band faces', () {
    CloudySettingsCard cardWith({
      required bool header,
      required bool footer,
      required List<CloudySettingRow> rows,
    }) => CloudySettingsCard(
      header: header ? const Text('Scaling') : null,
      footer: footer ? const Text('Saved a minute ago.') : null,
      rows: rows,
    );

    testWidgets(
      'desktop: 12 below a header on the first row and 12 above a footer on '
      'the last, the lines met',
      (tester) async {
        _window(tester, 900);
        final first = FocusNode();
        final last = FocusNode();
        addTearDown(first.dispose);
        addTearDown(last.dispose);
        await tester.pumpWidget(
          _scene(
            cardWith(
              header: true,
              footer: true,
              rows: [
                _fieldRow('Instance limit', CloudyInput(focusNode: first)),
                _switchRow('Telemetry'),
                _fieldRow('Warm pool', CloudyInput(focusNode: last)),
              ],
            ),
            width: 900 - 2 * _gap,
          ),
        );
        first.requestFocus();
        await _settle(tester);
        await _expectBand(tester, 0, lit: true, reason: 'under header');
        final p = _palette(tester);
        final s0 = _surfaceRect(tester, 0);
        final x = s0.left + 24.5;
        final (bytes0, width0) = await _pixels(tester);
        _expectColour(
          _at(bytes0, width0, Offset(x, s0.top + 11.5)),
          p.surface1,
          'gap under header',
        );
        _expectColour(
          _at(bytes0, width0, Offset(x, s0.top + 12.5)),
          p.surface2,
          'band under header',
        );
        _expectColour(
          _at(bytes0, width0, Offset(x, s0.bottom - 0.5)),
          p.surface2,
          'band meets the line below',
        );
        _expectColour(
          _at(bytes0, width0, Offset(x, s0.bottom + 0.5)),
          p.lineSoft,
          'line below the band',
        );
        last.requestFocus();
        await _settle(tester);
        await _expectBand(tester, 2, lit: true, reason: 'above footer');
        final s2 = _surfaceRect(tester, 2);
        final (bytes2, width2) = await _pixels(tester);
        _expectColour(
          _at(bytes2, width2, Offset(x, s2.top - 0.5)),
          p.lineSoft,
          'line above the band',
        );
        _expectColour(
          _at(bytes2, width2, Offset(x, s2.top + 0.5)),
          p.surface2,
          'band meets the line above',
        );
        _expectColour(
          _at(bytes2, width2, Offset(x, s2.bottom - 12.5)),
          p.surface2,
          'band above footer',
        );
        _expectColour(
          _at(bytes2, width2, Offset(x, s2.bottom - 11.5)),
          p.surface1,
          'gap above footer',
        );
      },
    );

    for (final brightness in Brightness.values) {
      for (final direction in TextDirection.values) {
        testWidgets('56-tall rows under a header and above a footer in '
            '${brightness.name} ${direction.name}', (tester) async {
          _window(tester, 900);
          final first = FocusNode();
          final last = FocusNode();
          addTearDown(first.dispose);
          addTearDown(last.dispose);
          await tester.pumpWidget(
            _scene(
              cardWith(
                header: true,
                footer: true,
                rows: [
                  _fieldRow('Instance limit', CloudyInput(focusNode: first)),
                  _switchRow('Telemetry'),
                  _fieldRow('Warm pool', CloudyInput(focusNode: last)),
                ],
              ),
              brightness: brightness,
              direction: direction,
              platform: TargetPlatform.android,
              width: 900 - 2 * _gap,
            ),
          );
          final p = _palette(tester);
          final band = _bandFill(p, dark: brightness == Brightness.dark);
          first.requestFocus();
          await _settle(tester);
          final s0 = _surfaceRect(tester, 0);
          expect(s0.height, 56, reason: 'fixture height');
          await _expectBand(tester, 0, lit: true, reason: 'under header');
          final (bytes0, width0) = await _pixels(tester);
          final x = s0.right - 200.5;
          _expectColour(
            _at(bytes0, width0, Offset(x, s0.top + 9.5)),
            p.surface1,
            '10 below header',
          );
          _expectColour(
            _at(bytes0, width0, Offset(x, s0.top + 10.5)),
            band,
            'band top under header',
          );
          _expectColour(
            _at(bytes0, width0, Offset(x, s0.bottom - 0.5)),
            band,
            'band meets the line below',
          );
          _expectColour(
            _at(bytes0, width0, Offset(x, s0.bottom + 0.5)),
            p.lineSoft,
            'line below',
          );
          last.requestFocus();
          await _settle(tester);
          final s2 = _surfaceRect(tester, 2);
          expect(s2.height, 56, reason: 'fixture height');
          await _expectBand(tester, 2, lit: true, reason: 'above footer');
          final (bytes2, width2) = await _pixels(tester);
          _expectColour(
            _at(bytes2, width2, Offset(x, s2.top - 0.5)),
            p.lineSoft,
            'line above',
          );
          _expectColour(
            _at(bytes2, width2, Offset(x, s2.top + 0.5)),
            band,
            'band meets the line above',
          );
          _expectColour(
            _at(bytes2, width2, Offset(x, s2.bottom - 10.5)),
            band,
            'band bottom above footer',
          );
          _expectColour(
            _at(bytes2, width2, Offset(x, s2.bottom - 9.5)),
            p.surface1,
            '10 above footer',
          );
        });
      }
    }

    testWidgets(
      'a one-row card with both header and footer keeps 5 above and 5 below '
      'in a 56-tall row',
      (tester) async {
        _window(tester, 900);
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          _scene(
            cardWith(
              header: true,
              footer: true,
              rows: [_fieldRow('Instance limit', CloudyInput(focusNode: node))],
            ),
            platform: TargetPlatform.android,
            width: 900 - 2 * _gap,
          ),
        );
        node.requestFocus();
        await _settle(tester);
        final s = _surfaceRect(tester, 0);
        expect(s.height, 56, reason: 'fixture height');
        await _expectBand(tester, 0, lit: true, reason: 'one row');
        final p = _palette(tester);
        final (bytes, width) = await _pixels(tester);
        final x = s.right - 200.5;
        _expectColour(
          _at(bytes, width, Offset(x, s.top + 4.5)),
          p.surface1,
          '4 above',
        );
        _expectColour(
          _at(bytes, width, Offset(x, s.top + 5.5)),
          p.surface2,
          'band top',
        );
        _expectColour(
          _at(bytes, width, Offset(x, s.bottom - 5.5)),
          p.surface2,
          'band bottom',
        );
        _expectColour(
          _at(bytes, width, Offset(x, s.bottom - 4.5)),
          p.surface1,
          '4 below',
        );
      },
    );

    for (final (name, header, footer, at, above, below) in [
      ('header only', true, false, 0, 10.0, 0.0),
      ('footer only', false, true, 1, 0.0, 10.0),
      ('header only, the field row last', true, false, 1, 0.0, 10.0),
      ('footer only, the field row first', false, true, 0, 10.0, 0.0),
    ]) {
      testWidgets(
        '$name at 56 tall: the floor gives way to that edge and the line is '
        'met',
        (tester) async {
          _window(tester, 900);
          final node = FocusNode();
          addTearDown(node.dispose);
          await tester.pumpWidget(
            _scene(
              cardWith(
                header: header,
                footer: footer,
                rows: [
                  for (var i = 0; i < 2; i++)
                    if (i == at)
                      _fieldRow('Instance limit', CloudyInput(focusNode: node))
                    else
                      _switchRow('Telemetry'),
                ],
              ),
              platform: TargetPlatform.android,
              width: 900 - 2 * _gap,
            ),
          );
          node.requestFocus();
          await _settle(tester);
          final s = _surfaceRect(tester, at);
          expect(s.height, 56, reason: 'fixture height');
          await _expectBand(tester, at, lit: true, reason: name);
          final p = _palette(tester);
          final (bytes, width) = await _pixels(tester);
          final x = s.right - 200.5;
          if (above > 0) {
            _expectColour(
              _at(bytes, width, Offset(x, s.top + above - 0.5)),
              p.surface1,
              'gap above',
            );
          } else {
            _expectColour(
              _at(bytes, width, Offset(x, s.top - 0.5)),
              p.lineSoft,
              'line above',
            );
          }
          _expectColour(
            _at(bytes, width, Offset(x, s.top + above + 0.5)),
            p.surface2,
            'band top',
          );
          _expectColour(
            _at(bytes, width, Offset(x, s.bottom - below - 0.5)),
            p.surface2,
            'band bottom',
          );
          if (below > 0) {
            _expectColour(
              _at(bytes, width, Offset(x, s.bottom - below + 0.5)),
              p.surface1,
              'gap below',
            );
          } else {
            _expectColour(
              _at(bytes, width, Offset(x, s.bottom + 0.5)),
              p.lineSoft,
              'line below',
            );
          }
        },
      );
    }
  });

  group("a field in an overlay joins no row, and a field in the portal's own "
      'child still joins', () {
    testWidgets(
      'a field in an OverlayPortal above a button row lights no band and '
      'reshapes nothing',
      (tester) async {
        _window(tester, 393);
        final node = FocusNode();
        addTearDown(node.dispose);
        final portal = OverlayPortalController();
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'Rename',
                  OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => Positioned(
                      left: 20,
                      top: 600,
                      width: 200,
                      child: CloudyInput(
                        focusNode: node,
                        placeholder: 'New name',
                      ),
                    ),
                    child: CloudyButton(label: 'Edit', onPressed: () {}),
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.android,
            width: 377,
          ),
        );
        await _settle(tester);
        final surface = _surface.at(1);
        expect(tester.getRect(surface).height, 56, reason: 'closed');
        portal.show();
        await _settle(tester);
        expect(tester.getRect(surface).height, 56, reason: 'open');
        node.requestFocus();
        await _settle(tester);
        expect(node.hasFocus, isTrue, reason: 'overlay field focused');
        expect(tester.getRect(surface).height, 56, reason: 'typing');
        await _expectBand(tester, 1, lit: false, reason: 'typing in overlay');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'a code field in a CloudyPopover above a button row lights no band and '
      'reshapes nothing',
      (tester) async {
        _window(tester, 393);
        final node = FocusNode();
        addTearDown(node.dispose);
        final portal = OverlayPortalController();
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'Pairing',
                  OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => Positioned(
                      left: 20,
                      top: 600,
                      width: 220,
                      child: CloudyPopover.still(
                        child: CloudyCodeField(
                          length: 6,
                          focusNode: node,
                          semanticLabel: 'Code',
                        ),
                      ),
                    ),
                    child: CloudyButton(label: 'Pair', onPressed: () {}),
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.android,
            width: 377,
          ),
        );
        await _settle(tester);
        final surface = _surface.at(1);
        expect(tester.getRect(surface).height, 56, reason: 'closed');
        portal.show();
        await _settle(tester);
        expect(tester.getRect(surface).height, 56, reason: 'open');
        node.requestFocus();
        await _settle(tester);
        expect(node.hasFocus, isTrue, reason: 'overlay code field focused');
        expect(tester.getRect(surface).height, 56, reason: 'typing');
        await _expectBand(tester, 1, lit: false, reason: 'typing in overlay');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'a segmented control in an OverlayPortal above a button row reshapes '
      'nothing',
      (tester) async {
        _window(tester, 393);
        final portal = OverlayPortalController();
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'View',
                  OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => Positioned(
                      left: 20,
                      top: 600,
                      width: 300,
                      child: CloudyPopover.still(
                        child: CloudySegmented(
                          segments: const ['List', 'Board'],
                          selectedIndex: 0,
                          onSelected: (_) {},
                        ),
                      ),
                    ),
                    child: CloudyButton(label: 'Switch', onPressed: () {}),
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.android,
            width: 377,
          ),
        );
        await _settle(tester);
        final surface = _surface.at(1);
        expect(tester.getRect(surface).height, 56, reason: 'closed');
        portal.show();
        await _settle(tester);
        expect(tester.getRect(surface).height, 56, reason: 'open');
        await _expectBand(tester, 1, lit: false, reason: 'segmented open');
      },
    );

    testWidgets(
      "an Apple's segmented control in a popover above a button row reshapes "
      'nothing',
      (tester) async {
        await CloudyGlassSupport.debugReset();
        addTearDown(CloudyGlassSupport.debugReset);
        GlassNative(tester).install();
        _window(tester, 393);
        final portal = OverlayPortalController();
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'View',
                  OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => Positioned(
                      left: 20,
                      top: 600,
                      width: 300,
                      child: CloudyPopover.still(
                        child: CloudySegmented(
                          segments: const ['Production', 'Staging'],
                          selectedIndex: 0,
                          onSelected: (_) {},
                        ),
                      ),
                    ),
                    child: CloudyButton(label: 'Switch', onPressed: () {}),
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.iOS,
            width: 377,
          ),
        );
        await tester.pumpAndSettle();
        final surface = _surface.at(1);
        final closed = tester.getRect(surface).height;
        final closedViews = find.byType(UiKitView).evaluate().length;
        portal.show();
        await tester.pumpAndSettle();
        expect(
          find.byType(UiKitView).evaluate().length,
          greaterThan(closedViews),
          reason: 'Apple segmented in the popover',
        );
        expect(tester.getRect(surface).height, closed, reason: 'open');
        await _expectBand(tester, 1, lit: false, reason: 'segmented open');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('an open menu above a row leaves it paired and unlit', (
      tester,
    ) async {
      _window(tester, 393);
      await tester.pumpWidget(
        _scene(
          CloudySettingsCard(
            rows: [
              _fieldRow(
                'Actions',
                CloudyMenu(
                  open: true,
                  onOpenChanged: (_) {},
                  anchor: CloudyButton(label: 'Actions', onPressed: () {}),
                  items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
                ),
              ),
            ],
          ),
          platform: TargetPlatform.android,
          width: 377,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyMenuItem), findsOneWidget);
      expect(tester.getRect(_surface.at(0)).height, 56, reason: 'row 0');
      await _expectBand(tester, 0, lit: false, reason: 'menu open');
    });

    testWidgets('an open select panel above a row leaves it paired and unlit', (
      tester,
    ) async {
      _window(tester, 393);
      await tester.pumpWidget(
        _scene(
          CloudySettingsCard(
            rows: [
              _fieldRow(
                'Default region',
                const CloudySelect<String>(
                  value: 'a',
                  options: [
                    CloudySelectOption(value: 'a', label: 'eu-west-2'),
                    CloudySelectOption(value: 'b', label: 'us-east-1'),
                  ],
                  onChanged: _noPick,
                ),
              ),
            ],
          ),
          platform: TargetPlatform.android,
          width: 377,
        ),
      );
      await _settle(tester);
      expect(tester.getRect(_surface.at(0)).height, 56, reason: 'row 0');
      await tester.tap(find.byKey(const ValueKey('cloudySelectTriggerBox')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('cloudySelectMenu')),
        findsOneWidget,
        reason: 'panel open',
      );
      expect(tester.getRect(_surface.at(0)).height, 56, reason: 'panel open');
      await _expectBand(tester, 0, lit: false, reason: 'panel open');
    });

    testWidgets(
      'an open command palette above a row leaves it paired and unlit',
      (tester) async {
        _window(tester, 393);
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _fieldRow(
                  'Commands',
                  CloudyCommandPalette(
                    open: true,
                    onOpenChanged: (_) {},
                    query: '',
                    onQueryChanged: (_) {},
                    groups: [
                      CloudyPaletteGroup('Navigate', [
                        CloudyPaletteItem(label: 'Go home', onPressed: () {}),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.android,
            width: 377,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cloudyPalettePanel')),
          findsOneWidget,
          reason: 'palette open',
        );
        expect(tester.getRect(_surface.at(0)).height, 56, reason: 'row 0');
        await _expectBand(tester, 0, lit: false, reason: 'palette open');
      },
    );

    testWidgets(
      'a field in a sheet and in a modal opened from a row lights no band '
      'and reshapes nothing',
      (tester) async {
        _window(tester, 393);
        final sheetNode = FocusNode();
        final modalNode = FocusNode();
        addTearDown(sheetNode.dispose);
        addTearDown(modalNode.dispose);
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'Note',
                  Builder(
                    builder: (context) => CloudyButton(
                      label: 'Open sheet',
                      onPressed: () => showCloudySheet<void>(
                        context: context,
                        builder: (context, scrollController) => Padding(
                          padding: const EdgeInsets.all(20),
                          child: CloudyInput(focusNode: sheetNode),
                        ),
                      ),
                    ),
                  ),
                ),
                _fieldRow(
                  'Service name',
                  Builder(
                    builder: (context) => CloudyButton(
                      label: 'Open modal',
                      onPressed: () => showCloudyModal<void>(
                        context: context,
                        useRootNavigator: false,
                        builder: (context) => CloudyModal(
                          head: const Text('Rename'),
                          body: CloudyInput(focusNode: modalNode),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.android,
            width: 377,
          ),
        );
        await _settle(tester);
        final sheetSurface = _surface.at(1);
        final modalSurface = _surface.at(2);
        expect(tester.getRect(sheetSurface).height, 56, reason: 'row 1');
        expect(tester.getRect(modalSurface).height, 56, reason: 'row 2');
        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        sheetNode.requestFocus();
        await tester.pumpAndSettle();
        expect(sheetNode.hasFocus, isTrue, reason: 'sheet field focused');
        expect(tester.getRect(sheetSurface).height, 56, reason: 'sheet');
        await _expectBand(tester, 1, lit: false, reason: 'sheet');
        Navigator.of(tester.element(find.byType(CloudyInput))).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open modal'));
        await tester.pumpAndSettle();
        modalNode.requestFocus();
        await tester.pumpAndSettle();
        expect(modalNode.hasFocus, isTrue, reason: 'modal field focused');
        expect(tester.getRect(modalSurface).height, 56, reason: 'modal');
        await _expectBand(tester, 2, lit: false, reason: 'modal');
      },
    );

    testWidgets(
      "a field in an OverlayPortal's own child still joins its row and lights "
      'the band',
      (tester) async {
        _window(tester, 393);
        final node = FocusNode();
        addTearDown(node.dispose);
        final portal = OverlayPortalController();
        await tester.pumpWidget(
          _scene(
            CloudySettingsCard(
              rows: [
                _switchRow('Auto-scale instances'),
                _fieldRow(
                  'Instance limit',
                  const CloudyInput(placeholder: 'Max'),
                ),
                _fieldRow(
                  'Warm pool',
                  OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => const SizedBox.shrink(),
                    child: CloudyInput(focusNode: node),
                  ),
                ),
              ],
            ),
            platform: TargetPlatform.android,
            width: 377,
          ),
        );
        await _settle(tester);
        final plain = tester.getRect(_surface.at(1)).height;
        final wrapped = tester.getRect(_surface.at(2)).height;
        expect(plain, greaterThan(56), reason: 'a field row stacks');
        expect(wrapped, plain, reason: 'the portal child joins the row');
        portal.show();
        await _settle(tester);
        node.requestFocus();
        await _settle(tester);
        expect(
          tester.getRect(_surface.at(2)).height,
          plain,
          reason: 'the portal open, its child joins the row',
        );
        await _expectBand(tester, 2, lit: true, reason: 'portal child');
        await _expectBand(tester, 1, lit: false, reason: 'portal child');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('the band in both themes, both directions, a wrapped label, the '
      'first, a middle and the last row, a card of one row', () {
    for (final brightness in Brightness.values) {
      for (final direction in TextDirection.values) {
        for (final (where, platform, window) in _platforms.take(4)) {
          for (final (shape, count, at) in [
            ('first of three', 3, 0),
            ('middle of three', 3, 1),
            ('last of three', 3, 2),
            ('one row', 1, 0),
          ]) {
            for (final scale in [1.0, 2.0]) {
              testWidgets('${brightness.name} ${direction.name} $where '
                  '$shape at ${scale}x', (tester) async {
                _window(tester, window);
                final node = FocusNode();
                addTearDown(node.dispose);
                await tester.pumpWidget(
                  _scene(
                    CloudySettingsCard(
                      rows: [
                        for (var i = 0; i < count; i++)
                          if (i == at)
                            _fieldRow(
                              'Most instances a traffic spike may add '
                              'before the pool stops growing',
                              CloudyInput(focusNode: node),
                            )
                          else
                            _switchRow('Telemetry $i'),
                      ],
                    ),
                    brightness: brightness,
                    platform: platform,
                    direction: direction,
                    width: window - 2 * _gap,
                    scale: scale,
                  ),
                );
                if (window < 768 || scale > 1) {
                  // The label wraps: two lines of 18 at least, scaled.
                  expect(
                    tester
                        .getSize(find.textContaining('Most instances'))
                        .height,
                    greaterThanOrEqualTo(2 * 18 * scale),
                  );
                }
                node.requestFocus();
                await _settle(tester);
                await _expectBand(tester, at, lit: true);
                for (var i = 0; i < count; i++) {
                  if (i != at) await _expectBand(tester, i, lit: false);
                }
              });
            }
          }
        }
      }
    }
  });

  group('on the band the field keeps its look and its text, the row its '
      'lines, at 4.5:1', () {
    for (final brightness in Brightness.values) {
      testWidgets(brightness.name, (tester) async {
        _window(tester, 900);
        final bareNode = FocusNode();
        final value = FocusNode();
        final empty = FocusNode();
        addTearDown(bareNode.dispose);
        addTearDown(value.dispose);
        addTearDown(empty.dispose);
        final controller = TextEditingController(text: '12');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _scene(
            Column(
              children: [
                CloudySettingsCard(
                  rows: [
                    _fieldRow(
                      'Instance limit',
                      CloudyInput(
                        focusNode: value,
                        controller: controller,
                        placeholder: 'Max',
                      ),
                    ),
                    _fieldRow(
                      'Warm pool',
                      CloudyInput(focusNode: empty, placeholder: 'Workers'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // A field focused outside any row: the look to keep.
                SizedBox(
                  width: 160,
                  child: CloudyInput(focusNode: bareNode, placeholder: 'Max'),
                ),
              ],
            ),
            brightness: brightness,
          ),
        );
        final p = _palette(tester);
        final fields = find.byType(CloudyInput);
        final borders = find.byKey(const ValueKey('cloudyInputBorder'));
        Decoration? look(Finder field) => tester
            .widget<AnimatedContainer>(
              find.descendant(of: field, matching: borders),
            )
            .foregroundDecoration;
        bareNode.requestFocus();
        await _settle(tester);
        final bareLook = look(fields.at(2));
        for (final (node, row) in [(value, 0), (empty, 1)]) {
          node.requestFocus();
          await _settle(tester);
          await _expectBand(tester, row, lit: true, reason: 'contrast');
          final field = fields.at(row);
          expect(look(field), bareLook, reason: 'row $row border');
          final (bytes, width) = await _pixels(tester);
          final origin = tester.getTopLeft(find.byKey(_boundary));
          final box = tester.getRect(field).shift(-origin);
          final well = _at(
            bytes,
            width,
            Offset(box.right - 6.5, box.center.dy),
          );
          _expectColour(well, p.well, 'row $row well');
          final band = await _bandPixel(tester, row);
          _expectColour(
            band,
            _bandFill(p, dark: brightness == Brightness.dark),
            'row $row band',
          );
          // The label, the description and the placeholder, each on the
          // ground it paints on: the band, or the field's own well.
          final texts = paintedTexts(
            tester,
            find.byType(CloudySettingRow).at(row),
            band,
          );
          expect(
            texts.map((t) => t.text),
            containsAll(<String>[
              if (row == 0) 'Instance limit' else 'Warm pool',
              'Hard cap for the worker pool.',
              if (row == 1) 'Workers',
            ]),
          );
          for (final text in texts) {
            expect(
              text.ratio,
              greaterThanOrEqualTo(4.5),
              reason: '"${text.text}" on ${text.ground}',
            );
          }
          final typed = tester
              .widget<EditableText>(
                find.descendant(of: field, matching: find.byType(EditableText)),
              )
              .style
              .color!;
          expect(contrastRatio(typed, well), greaterThanOrEqualTo(4.5));
        }
      });
    }
  });
}
