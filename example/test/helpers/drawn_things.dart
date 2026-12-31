// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What is drawn on the screen now, thing by thing: every text, ground, drawing
// and control with its place, how much of it shows and how strong it is. It is
// read by painting the page once more onto a canvas that only takes notes, so a
// part that draws itself is seen as well as one built of widgets.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Whose a widget is.
enum Maker {
  /// The package's.
  package,

  /// The example's own.
  app,

  /// Flutter's.
  flutter,
}

/// Tells the package's widgets from those of the app and of Flutter, by where
/// their classes are written.
class Makers {
  Makers._(this._package, this._app);

  /// Reads the sources; tests run in the example's folder.
  factory Makers.read() {
    Set<String> classes(String folder) => {
      for (final file in Directory(folder).listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in _class.allMatches(file.readAsStringSync()))
            match[1]!,
    };
    final makers = Makers._(classes('../lib'), classes('lib'));
    if (makers._package.isEmpty || makers._app.isEmpty) {
      throw StateError('No classes were found from ${Directory.current.path}');
    }
    return makers;
  }

  static final RegExp _class = RegExp(
    r'^(?:(?:abstract|base|final|sealed|interface|mixin) )*class (\w+)',
    multiLine: true,
  );

  final Set<String> _package;
  final Set<String> _app;
  final Expando<Maker> _made = Expando();

  /// The class of [widget], without what it is of.
  static String nameOf(Widget widget) =>
      '${widget.runtimeType}'.split('<').first;

  /// Whose [element]'s widget is.
  Maker of(Element element) => _made[element] ??= _find(element);

  Maker _find(Element element) {
    final name = nameOf(element.widget);
    final (package, app) = (_package.contains(name), _app.contains(name));
    // Both have one of that name. A private class is made where it is written.
    if (package && app) {
      return writtenInApp(element) ? Maker.app : Maker.package;
    }
    return package
        ? Maker.package
        : app
        ? Maker.app
        : Maker.flutter;
  }

  /// Whether the app's code made [element]'s widget, whosever class it is.
  bool writtenInApp(Element element) =>
      placeOf(element)?.contains('/example/lib/') ?? false;

  /// The file and line that made [element]'s widget.
  static String? placeOf(Element element) {
    final json = element.toDiagnosticsNode().toJsonMap(
      InspectorSerializationDelegate(service: WidgetInspectorService.instance),
    );
    if (json['creationLocation'] case {
      'file': final String file,
      'line': final int line,
    }) {
      return '$file:$line';
    }
    return null;
  }
}

/// One thing that is drawn.
class Drawn {
  Drawn._(this.object, this.turn);

  /// Where [box] stands on the screen.
  static Rect placeOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  /// What draws it.
  final RenderObject object;

  /// How many things are drawn before it.
  final int turn;

  /// Where it stands, whether it can be seen there or not.
  Rect rect = Rect.zero;

  /// What of it is not cut off.
  Rect seen = Rect.zero;

  /// How strong its strongest part is, from 0 to 1.
  double strength = 0;

  /// What it says; empty for a ground or a drawing.
  String says = '';

  /// The colour its pieces come to, small ones left out; null for a shade or a
  /// picture.
  Color? colour = const Color(0x00000000);

  bool _none = true;

  /// Whether it is words that cannot be read, set anew by the part that draws
  /// them.
  bool silent = false;

  /// Where the same words stand once more, as plain as here.
  Rect? twin;

  /// Whether something drawn after it lies over the whole of it.
  bool covered = false;

  /// Whether a person can see it.
  bool get shows =>
      !covered && strength > 0.05 && seen.width > 0.5 && seen.height > 0.5;

  /// How many pieces it is drawn in: with another one more or less it is as
  /// large as they are, and has not moved.
  int pieces = 0;

  /// How large its largest piece is.
  double largest = 0;

  /// Whether it is one thing with one place, and not several grounds that one
  /// part draws beside each other.
  bool get isOne => largest >= rect.width * rect.height * 0.8;

  void _add(Rect rect, Rect seen, double strength, Color? colour) {
    pieces++;
    covered = false;
    this.rect = _none ? rect : this.rect.expandToInclude(rect);
    if (!seen.isEmpty) {
      this.seen = this.seen.isEmpty ? seen : this.seen.expandToInclude(seen);
    }
    this.strength = math.max(this.strength, strength);
    _none = false;
    final all = this.rect;
    final area = rect.width * rect.height;
    largest = math.max(largest, area);
    if (area < all.width * all.height * 0.6) return;
    final under = this.colour;
    this.colour = colour == null || under == null
        ? null
        : Color.alphaBlend(colour, under);
  }
}

/// All that is drawn on the screen in one picture.
class Screen {
  Screen._(this.things, {required this.pictured});

  /// Reads the screen as it was drawn last.
  factory Screen.of(WidgetTester tester) {
    final view = tester.binding.renderViews.first;
    final ratio = tester.view.devicePixelRatio;
    final Size(:width, :height) = tester.view.physicalSize / ratio;
    // Nothing is seen under a keyboard.
    final covered = tester.view.viewInsets.bottom / ratio;
    final notes = _Notes(Offset.zero & Size(width, height - covered));
    if (view.child case final child?) {
      _Reader(notes).paintChild(child, Offset.zero);
    }
    return Screen._(notes.things, pictured: notes.pictured);
  }

  /// What is drawn, by what draws it.
  final Map<RenderObject, Drawn> things;

  /// Whether a part of the page is drawn as a picture of itself, as pages are
  /// while one takes the other's place: what is in it is not read.
  final bool pictured;
}

/// Takes notes of what is drawn, where the matrix, the cuts and the fades round
/// it put it.
class _Notes implements Canvas {
  _Notes(Rect screen) : _cut = screen;

  final Map<RenderObject, Drawn> things = {};
  bool pictured = false;

  /// Who draws now.
  RenderObject? by;

  Matrix4 _matrix = Matrix4.identity();
  Rect _cut;
  double _fade = 1;

  // Set while a mask is drawn: it takes away and puts nothing there.
  bool _mask = false;
  final List<(Matrix4, Rect, double, bool)> _saved = [];

  @override
  void save() => _saved.add((_matrix.clone(), _cut, _fade, _mask));

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    save();
    _fade *= paint.color.a;
    _mask = _mask || _takesAway(paint);
  }

  @override
  void restore() {
    final (matrix, cut, fade, mask) = _saved.removeLast();
    _matrix = matrix;
    _cut = cut;
    _fade = fade;
    _mask = mask;
  }

  @override
  int getSaveCount() => _saved.length + 1;

  @override
  void restoreToCount(int count) {
    while (_saved.length + 1 > count) {
      restore();
    }
  }

  static bool _takesAway(Paint paint) => switch (paint.blendMode) {
    BlendMode.dstIn ||
    BlendMode.dstOut ||
    BlendMode.clear ||
    BlendMode.dstATop => true,
    _ => false,
  };

  void fade(double by) => _fade *= by;

  @override
  void translate(double dx, double dy) =>
      _matrix.translateByDouble(dx, dy, 0, 1);

  @override
  void scale(double sx, [double? sy]) =>
      _matrix.scaleByDouble(sx, sy ?? sx, 1, 1);

  @override
  void rotate(double radians) => _matrix.rotateZ(radians);

  @override
  void skew(double sx, double sy) => _matrix.multiply(
    Matrix4.identity()
      ..setEntry(0, 1, sx)
      ..setEntry(1, 0, sy),
  );

  @override
  void transform(Float64List matrix4) =>
      _matrix.multiply(Matrix4.fromFloat64List(matrix4));

  @override
  Float64List getTransform() => _matrix.storage;

  Rect _placed(Rect rect) => MatrixUtils.transformRect(_matrix, rect);

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    if (clipOp == ui.ClipOp.intersect) _cutTo(rect);
  }

  void _cutTo(Rect rect) {
    final to = _cut.intersect(_placed(rect));
    _cut = to.width <= 0 || to.height <= 0 ? Rect.zero : to;
  }

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _cutTo(rrect.outerRect);

  @override
  void clipRSuperellipse(
    ui.RSuperellipse rsuperellipse, {
    bool doAntiAlias = true,
  }) => _cutTo(rsuperellipse.outerRect);

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _cutTo(path.getBounds());

  @override
  Rect getLocalClipBounds() => MatrixUtils.inverseTransformRect(_matrix, _cut);

  @override
  Rect getDestinationClipBounds() => _cut;

  void _note(Rect rect, Color? colour) {
    final by = this.by;
    if (by == null || _mask || !rect.isFinite) return;
    final strength = _fade * (colour?.a ?? 1);
    if (strength < 0.02) return;
    final thing = things[by] ??= Drawn._(by, things.length);
    final at = _placed(rect);
    final seen = at.intersect(_cut);
    thing._add(
      at,
      seen.width <= 0 || seen.height <= 0 ? Rect.zero : seen,
      strength,
      colour?.withValues(alpha: strength),
    );
  }

  // Hides what lies under a ground that lets nothing through.
  void _cover(Rect rect, Paint paint) {
    if (paint.style != PaintingStyle.fill ||
        paint.shader != null ||
        paint.blendMode != BlendMode.srcOver ||
        _mask ||
        _fade * paint.color.a < 0.97) {
      return;
    }
    final over = _placed(rect).intersect(_cut);
    if (over.width < 40 || over.height < 20) return;
    for (final thing in things.values) {
      if (identical(thing.object, by) || thing.covered) continue;
      thing.covered = over.expandToInclude(thing.seen) == over;
    }
  }

  void _drawn(Rect rect, Paint paint) {
    if (_takesAway(paint)) return;
    final wide = paint.style == PaintingStyle.stroke
        ? paint.strokeWidth / 2
        : 0.0;
    _note(rect.inflate(wide), paint.shader == null ? paint.color : null);
  }

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    final by = this.by;
    final (says, colour) = switch (by) {
      RenderParagraph(:final text) => (
        text.toPlainText(includeSemanticsLabels: false),
        text.style?.color,
      ),
      RenderEditable(:final text) => (
        text?.toPlainText() ?? '',
        text?.style?.color,
      ),
      _ => ('', null),
    };
    // Words on their way from one page to another are drawn by what flies, and
    // are the same words.
    if (by is RenderParagraph) {
      _words[paragraph] = (by, says, colour);
    } else if (_words[paragraph] case (final own, final says, final colour)?) {
      this.by = own;
      _wordsAt(paragraph, offset, says, colour);
      this.by = by;
      return;
    }
    if (by is RenderParagraph && says.trim().isEmpty) return;
    _wordsAt(paragraph, offset, says, colour);
  }

  static final Expando<(RenderObject, String, Color?)> _words = Expando();

  void _wordsAt(
    ui.Paragraph paragraph,
    Offset offset,
    String says,
    Color? colour,
  ) {
    // The room it was given can be wider than its letters are, and so is a line
    // that ends with a space.
    final known = _letters[paragraph];
    final letters = known != null && known.$1 == paragraph.width
        ? known.$2
        : _lettersOf(paragraph);
    _letters[paragraph] = (paragraph.width, letters);
    if (letters == null) return;
    // Drawn once more by what flies, it is where it is plainer.
    if (things[by] case final one? when one.says.isNotEmpty) {
      final here = _placed(letters.shift(offset));
      final strength = _fade * (colour?.a ?? 1);
      if ((here.topLeft - one.rect.topLeft).distance > 2) {
        if (strength > 0.5 && one.strength > 0.5) one.twin = here;
        if (strength <= one.strength) return;
        things.remove(by);
      }
    }
    _note(letters.shift(offset), colour);
    if (things[by] case final thing?) {
      thing
        ..says = says
        ..silent = says.isEmpty;
    }
  }

  static Rect? _lettersOf(ui.Paragraph paragraph) => paragraph
      .computeLineMetrics()
      .map(
        (line) => Rect.fromLTWH(
          line.left,
          line.baseline - line.ascent,
          line.width,
          line.height,
        ),
      )
      .fold<Rect?>(null, (all, line) => all?.expandToInclude(line) ?? line);

  // With the width it was set in last: the same words are set again.
  static final Expando<(double, Rect?)> _letters = Expando();

  @override
  void drawRect(Rect rect, Paint paint) {
    _cover(rect, paint);
    _drawn(rect, paint);
  }

  @override
  void drawRRect(RRect rrect, Paint paint) {
    _cover(rrect.outerRect, paint);
    _drawn(rrect.outerRect, paint);
  }

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) =>
      _drawn(outer.outerRect, paint);

  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, Paint paint) {
    _cover(rsuperellipse.outerRect, paint);
    _drawn(rsuperellipse.outerRect, paint);
  }

  @override
  void drawOval(Rect rect, Paint paint) => _drawn(rect, paint);

  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      _drawn(Rect.fromCircle(center: c, radius: radius), paint);

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) => _drawn(rect, paint);

  @override
  void drawPath(Path path, Paint paint) {
    final all = path.getBounds();
    // What is painted round a window reaches as far as it likes.
    final round = path.fillType == PathFillType.evenOdd && all.width > 120;
    if (!round) _drawn(all, paint);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) =>
      _drawn(Rect.fromPoints(p1, p2), paint);

  @override
  void drawPoints(ui.PointMode pointMode, List<Offset> points, Paint paint) {
    for (final point in points) {
      _drawn(point & Size.zero, paint);
    }
  }

  // A picture of a part of the page is drawn by what shows the part itself at
  // other times.
  void _image(Rect to, Paint paint) {
    if (by is! RenderImage) pictured = true;
    _drawn(to, paint);
  }

  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) => _image(
    offset & Size(image.width.toDouble(), image.height.toDouble()),
    paint,
  );

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) =>
      _image(dst, paint);

  // A shadow, a whole layer of colour and whatever else a canvas can do stand
  // for nothing that has a place of its own.
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Reader extends ClipContext implements PaintingContext {
  _Reader(this.canvas);

  @override
  final _Notes canvas;

  @override
  Rect get estimatedBounds => Rect.largest;

  void _within(VoidCallback paint, [VoidCallback? before]) {
    canvas.save();
    before?.call();
    paint();
    canvas.restore();
  }

  @override
  void paintChild(RenderObject child, Offset offset) {
    final round = canvas.by;
    canvas.by = child;
    // One with a layer of its own has its place and its fade there, and not in
    // its paint. It is painted from where it is in earnest: some keep that in
    // their layers, which are on the screen.
    if (child.isRepaintBoundary) {
      final layer = child.debugLayer;
      final around = _layer;
      _layer = layer ?? around;
      _within(() => child.paint(this, Offset.zero), () {
        canvas.translate(offset.dx, offset.dy);
        if (layer case OpacityLayer(:final alpha?)) canvas.fade(alpha / 255);
      });
      _layer = around;
    } else {
      _within(() => child.paint(this, offset));
    }
    canvas.by = round;
  }

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) {
    _within(() => painter(this, offset), () {
      if (clipBehavior != Clip.none) canvas.clipRect(clipRect.shift(offset));
    });
    return oldLayer;
  }

  @override
  ClipRRectLayer? pushClipRRect(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RRect clipRRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRRectLayer? oldLayer,
  }) {
    pushClipRect(
      needsCompositing,
      offset,
      clipRRect.outerRect,
      painter,
      clipBehavior: clipBehavior,
    );
    return oldLayer;
  }

  @override
  ClipRSuperellipseLayer? pushClipRSuperellipse(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    ui.RSuperellipse clipRSuperellipse,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRSuperellipseLayer? oldLayer,
  }) {
    pushClipRect(
      needsCompositing,
      offset,
      clipRSuperellipse.outerRect,
      painter,
      clipBehavior: clipBehavior,
    );
    return oldLayer;
  }

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) {
    pushClipRect(
      needsCompositing,
      offset,
      clipPath.getBounds(),
      painter,
      clipBehavior: clipBehavior,
    );
    return oldLayer;
  }

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    _within(() => painter(this, offset), () {
      canvas
        ..translate(offset.dx, offset.dy)
        ..transform(transform.storage)
        ..translate(-offset.dx, -offset.dy);
    });
    return oldLayer;
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    _within(() => painter(this, Offset.zero), () {
      canvas
        ..translate(offset.dx, offset.dy)
        ..fade(alpha / 255);
    });
    return oldLayer ?? OpacityLayer(alpha: alpha, offset: offset);
  }

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) {
    _within(() => painter(this, offset), () {
      switch (childLayer) {
        case OffsetLayer(offset: final by) || LeaderLayer(offset: final by):
          canvas.translate(by.dx, by.dy);
        case FollowerLayer():
          final way = childLayer.getLastTransform();
          if (way != null) canvas.transform(way.storage);
        case _:
      }
      switch (childLayer) {
        case OpacityLayer(:final alpha?):
          canvas.fade(alpha / 255);
        case TransformLayer(:final transform?):
          canvas.transform(transform.storage);
        case _:
      }
    });
  }

  @override
  ColorFilterLayer pushColorFilter(
    Offset offset,
    ui.ColorFilter colorFilter,
    PaintingContextCallback painter, {
    ColorFilterLayer? oldLayer,
  }) {
    painter(this, offset);
    return oldLayer ?? ColorFilterLayer(colorFilter: colorFilter);
  }

  @override
  void addLayer(Layer layer) => canvas.pictured = true;

  // The layer of the part that is read now.
  ContainerLayer? _layer;

  // One that hears of its picture only once goes on hearing of the real one.
  @override
  VoidCallback addCompositionCallback(CompositionCallback callback) =>
      _layer?.addCompositionCallback(callback) ?? () {};

  // What only tells the engine how to keep a picture draws nothing.
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The element that made [object].
Element? elementOf(RenderObject object) => switch (object.debugCreator) {
  DebugCreator(:final element) when element.mounted => element,
  _ => null,
};
