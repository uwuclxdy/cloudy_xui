// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyImagePlaceholder: the place of a picture or a drawing that is not there
// yet: a quiet block with the sign of a picture and a word for what belongs
// there, never a picture standing in for it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnWords;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/laid_ground.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// The place of a picture that is not there yet. It takes the width it is given
/// and derives its height from [aspectRatio], so it needs a bounded width.
///
/// ```dart
/// CloudyImagePlaceholder(label: 'shot.png 1200x900', aspectRatio: 4 / 3)
/// ```
///
/// Where the place is too small to read [label] in, the sign stands there
/// alone and a screen reader still says it.
class CloudyImagePlaceholder extends StatelessWidget {
  /// Constructs a [CloudyImagePlaceholder].
  const CloudyImagePlaceholder({
    required this.label,
    super.key,
    this.aspectRatio = 16 / 9,
  });

  /// What belongs here, as typed: a file name and its size, in sentence case.
  final String label;

  /// Width over height, 16 / 9 by default.
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final drawn = cloudyDrawnWords(label);
    return Semantics(
      container: true,
      label: label,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ClipRRect(
          key: const ValueKey('cloudyImagePlaceholderBody'),
          borderRadius: CloudyGround.maybeOf(context) == null
              ? CloudyRadii.allBlock
              : CloudyRadii.allNested,
          child: ColoredBox(
            color: cloudyLaidColour(context),
            child: ExcludeSemantics(
              child: CustomMultiChildLayout(
                delegate: _Place(),
                children: [
                  LayoutId(id: _Part.sign, child: const CloudyPictureSign()),
                  LayoutId(
                    id: _Part.words,
                    child: cloudyCopiesDrawn(
                      drawn,
                      Text(
                        drawn,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: CloudyType.note.copyWith(color: p.text4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sign of a picture, as large as its place lets it be. Internal: the image
/// placeholder and an empty sona show it.
class CloudyPictureSign extends StatelessWidget {
  /// Constructs the sign.
  const CloudyPictureSign({super.key});

  /// How large it is where there is room.
  static const double edge = 24;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: IconTheme(
      data: IconThemeData(
        color: CloudyTokens.of(context).palette.text4,
        size: edge,
      ),
      child: const CloudyIcon(CloudyIcons.photo),
    ),
  );
}

enum _Part { sign, words }

/// The sign over the words, both in the middle.
class _Place extends MultiChildLayoutDelegate {
  static const double _gap = CloudySpace.line;

  // Narrower than this, words are cut to nothing.
  static const double _least = 88;

  @override
  void performLayout(Size size) {
    final sign = layoutChild(_Part.sign, BoxConstraints.loose(size * 0.6));
    final wide = math.max(0, size.width - 2 * CloudySpace.inset).toDouble();
    final words = layoutChild(_Part.words, BoxConstraints(maxWidth: wide));
    final both = sign.height + _gap + words.height;
    final reads =
        size.width >= _least && both + 2 * CloudySpace.nested <= size.height;
    final top = (size.height - (reads ? both : sign.height)) / 2;
    positionChild(_Part.sign, Offset((size.width - sign.width) / 2, top));
    positionChild(
      _Part.words,
      // Out of the clip where there is no room for them.
      Offset(
        (size.width - words.width) / 2,
        reads ? top + sign.height + _gap : size.height + words.height,
      ),
    );
  }

  @override
  bool shouldRelayout(_Place oldDelegate) => false;
}
