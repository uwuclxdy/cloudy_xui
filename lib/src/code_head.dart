// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The line over code, over a log or over a change, which says what they are,
// and the ground all of them lie on. The line stands close over what it names
// and starts where that starts, so the two read as one thing.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words_ground.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The line a `CloudyCodeBlock` or a `CloudyLogView` carries on top, and a
/// file's own line where an app shows one over a view of its own.
///
/// A path is cut from its front: `lib/settings/page.dart` becomes
/// `…/settings/page.dart`, then `…/page.dart`. It gives way to [language]
/// first; only once it is gone does [language] itself end in `…`. A screen
/// reader hears both whole, as one.
///
/// ```dart
/// const CloudyCodeHead(fileName: 'web/deploy.sh', language: 'Lines 12 to 40')
/// ```
class CloudyCodeHead extends StatelessWidget {
  /// Constructs a [CloudyCodeHead].
  const CloudyCodeHead({
    super.key,
    this.fileName,
    this.language,
    this.trailing,
  });

  /// The file's name, or its path with `/` between the folders; the command,
  /// over what it wrote.
  final String? fileName;

  /// One word about it: the language, an exit status, `Lines 12 to 40`. It
  /// stands at the end, or leads a strip with no [fileName].
  final String? language;

  /// What ends the line, at its own size and as far in as the words at the
  /// other end: a count of changes, a mark.
  final Widget? trailing;

  static const double _over = 10;
  static const double _under = CloudySpace.line;

  /// The middle of the words, from the top of the strip. Internal.
  static double middle(TextScaler scaler) => _over + _line(scaler) / 2;

  /// The height of a strip of words alone. Internal.
  static double height(TextScaler scaler) => _over + _line(scaler) + _under;

  static double _line(TextScaler scaler) =>
      scaler.scale(CloudyType.note.fontSize!) * CloudyType.note.height!;

  @override
  Widget build(BuildContext context) {
    final strip = CloudyCodeStrip(
      path: fileName,
      note: language,
      trailing: switch (trailing) {
        null => null,
        final trailing => CloudyApart(child: trailing),
      },
    );
    if (CloudyCodeGround._holds(context)) return strip;
    return CloudyCodeGround._(foot: false, child: strip);
  }
}

/// An action takes the full end of the strip, including its padding. Internal.
class CloudyCodeStrip extends StatelessWidget {
  /// Constructs the strip.
  const CloudyCodeStrip({
    required this.path,
    super.key,
    this.note,
    this.trailing,
    this.action,
  });

  /// The file name, cut from the front.
  final String? path;

  /// The word after the name.
  final String? note;

  /// What stands beside the words.
  final Widget? trailing;

  /// A button flush with the end of the strip.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final words = _HeadWords(path: path, note: note);
    return Padding(
      key: const ValueKey('cloudyCodeHead'),
      padding: action == null
          ? const EdgeInsets.fromLTRB(
              CloudySpace.inset,
              CloudyCodeHead._over,
              CloudySpace.inset,
              CloudyCodeHead._under,
            )
          : const EdgeInsets.only(left: CloudySpace.inset),
      child: trailing == null && action == null
          ? words
          : Row(
              textDirection: TextDirection.ltr,
              children: [
                Expanded(child: words),
                if (trailing != null) const SizedBox(width: CloudySpace.inset),
                ?trailing,
                ?action,
              ],
            ),
    );
  }
}

/// The lowest tone, which code lies on: one box round the strip and the lines
/// under it. Internal.
class CloudyCodeGround extends StatelessWidget {
  /// Constructs the ground.
  const CloudyCodeGround({
    required this.child,
    super.key,
    this.clips = false,
    this.goesOn,
    this.startStays = false,
  }) : foot = true;

  const CloudyCodeGround._({required this.foot, required this.child})
    : clips = false,
      goesOn = null,
      startStays = false;

  /// Whether the box ends here; a strip alone runs on into what follows it.
  final bool foot;

  /// Whether the corners cut [child], for lines that scroll past them.
  final bool clips;

  /// The axis the lines scroll along: the box then shows at which side they go
  /// on, and cuts them there. Null shows nothing.
  final Axis? goesOn;

  /// See [CloudyCutGround.startStays].
  final bool startStays;

  /// What lies on it.
  final Widget child;

  static bool _holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_OnCode>() != null;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final corners = CloudyGround.maybeOf(context) == null
        ? CloudyRadii.allBlock
        : CloudyRadii.allNested;
    final preview = foot ? CloudyPreview.maybeOf(context) : null;
    final content = CloudyWordsGround(
      ground: p.well,
      child: _OnCode(child: preview?.lines(child) ?? child),
    );
    const key = ValueKey('cloudyCodeGround');
    if (goesOn case final axis?) {
      return CloudyCutGround(
        key: key,
        axis: axis,
        colour: p.well,
        corners: corners,
        startStays: startStays,
        child: content,
      );
    }
    return DecoratedBox(
      key: key,
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: foot
            ? corners
            : BorderRadius.vertical(top: corners.topLeft),
      ),
      child: clips ? ClipRRect(borderRadius: corners, child: content) : content,
    );
  }
}

class _OnCode extends InheritedWidget {
  const _OnCode({required super.child});

  @override
  bool updateShouldNotify(_OnCode oldWidget) => false;
}

/// A path and a word about it on one line, the word at the end or alone at the
/// start. The path starts where the lines under it start: at the left in any
/// language, as code does.
class _HeadWords extends LeafRenderObjectWidget {
  const _HeadWords({required this.path, required this.note});

  final String? path;
  final String? note;

  @override
  RenderCloudyHeadWords createRenderObject(BuildContext context) =>
      RenderCloudyHeadWords()..take(context, path, note);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyHeadWords renderObject,
  ) => renderObject.take(context, path, note);
}

/// The strip's words, fitted into its room as they are drawn. Internal.
class RenderCloudyHeadWords extends RenderBox
    with RelayoutWhenSystemFontsChangeMixin {
  final TextPainter _path = TextPainter(
    textDirection: TextDirection.ltr,
    maxLines: 1,
  );
  final TextPainter _note = TextPainter(maxLines: 1, ellipsis: '…');

  // What was handed in; [_look] also holds how it is drawn.
  String _folders = '';
  String _name = '';
  String _said = '';
  Object? _look;
  late TextStyle _nameStyle;
  late TextStyle _foldersStyle;
  TextDirection _direction = TextDirection.ltr;

  // The room the painters are fitted to.
  double? _fitted;

  /// Takes what the strip says and how it is written at [context].
  void take(BuildContext context, String? path, String? note) {
    final p = CloudyTokens.of(context).palette;
    final weight = MediaQuery.boldTextOf(context) ? FontWeight.bold : null;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final look = (path, note, p.text2, p.text3, weight, scaler, direction);
    if (look == _look) return;
    _look = look;
    final cut = (path ?? '').lastIndexOf('/') + 1;
    _folders = (path ?? '').substring(0, cut);
    _name = (path ?? '').substring(cut);
    _said = [?path, ?note].join('\n');
    _direction = direction;
    _foldersStyle = CloudyType.note.copyWith(
      color: p.text3,
      fontWeight: weight,
    );
    _nameStyle = CloudyType.group.copyWith(color: p.text2, fontWeight: weight);
    _path.textScaler = scaler;
    _note
      ..textScaler = scaler
      ..textDirection = cloudyRunsBack(note ?? '')
          ? direction
          : TextDirection.ltr
      ..text = TextSpan(
        text: cloudyDrawnWords(note ?? ''),
        style: _foldersStyle,
      );
    _fitted = null;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  /// The path as it is drawn.
  String get drawn => _path.plainText;

  double get _gap =>
      _path.plainText.isEmpty || _note.plainText.isEmpty ? 0 : _between;
  static const double _between = CloudySpace.inset;

  double _write(String folders, String name) {
    _path
      ..text = TextSpan(
        children: [
          TextSpan(text: cloudyDrawnCode(folders), style: _foldersStyle),
          TextSpan(text: cloudyDrawnCode(name), style: _nameStyle),
        ],
      )
      ..layout();
    return _path.width;
  }

  // The longest end of the path that fits in [room]: folder by folder, then
  // sign by sign.
  void _writeIn(double room) {
    if (_write(_folders, _name) <= room || _name.isEmpty) return;
    var folders = _folders;
    while (folders.isNotEmpty) {
      folders = folders.substring(folders.indexOf('/') + 1);
      if (_write('…/$folders', _name) <= room) return;
    }
    final signs = _name.characters;
    var (fits, most) = (0, signs.length);
    while (fits < most) {
      final half = (fits + most + 1) ~/ 2;
      if (_write('', '…${signs.takeLast(half)}') <= room) {
        fits = half;
      } else {
        most = half - 1;
      }
    }
    if (_write('', '…${signs.takeLast(fits)}') > room) _write('', '');
  }

  void _fit(double width) {
    if (width == _fitted) return;
    _fitted = width;
    _note.layout();
    if (!width.isFinite) {
      _write(_folders, _name);
      return;
    }
    final beside = _note.width == 0 ? 0 : _note.width + _between;
    _writeIn(math.max(0, width - beside));
    if (_note.width > width) _note.layout(maxWidth: math.max(0, width));
  }

  // Both are written on one line, whichever of them is there.
  double get _high => math.max(_path.preferredLineHeight, _note.height);

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) {
    _fit(double.infinity);
    return _path.width + _gap + _note.width;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    _fit(constraints.maxWidth);
    return constraints.constrain(
      Size(
        constraints.hasBoundedWidth
            ? constraints.maxWidth
            : _path.width + _gap + _note.width,
        _high,
      ),
    );
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    _fit(constraints.maxWidth);
    return _note.computeDistanceToActualBaseline(baseline);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      computeDryBaseline(constraints, baseline);

  @override
  void performLayout() => size = computeDryLayout(constraints);

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _said
      ..textDirection = _direction;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // A measure since the last layout may have fitted them to another room.
    _fit(constraints.maxWidth);
    final alone = _path.plainText.isEmpty && !_said.contains('\n');
    if (_path.plainText.isNotEmpty) _path.paint(context.canvas, offset);
    if (_note.plainText.isNotEmpty) {
      _note.paint(
        context.canvas,
        offset + Offset(alone ? 0 : size.width - _note.width, 0),
      );
    }
  }

  @override
  void dispose() {
    _path.dispose();
    _note.dispose();
    super.dispose();
  }
}
