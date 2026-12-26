// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A short text in a page that is read from the right: a path, a size and a
// number with its unit keep their order there, and stand on the side the page
// gives them. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyRunsBack;
import 'package:flutter/widgets.dart';

/// A [Text] whose words keep their order in a page that is read from the
/// right, unless one of them is read from there too. Internal.
class CloudyOwnWay extends StatelessWidget {
  /// Draws [words].
  const CloudyOwnWay(
    this.words, {
    super.key,
    this.textKey,
    this.style,
    this.textAlign,
    this.maxLines,
    this.softWrap,
    this.overflow,
  });

  /// What it says.
  final String words;

  /// The key of the [Text].
  final Key? textKey;

  /// See [Text.style].
  final TextStyle? style;

  /// See [Text.textAlign]: a start and an end are the page's.
  final TextAlign? textAlign;

  /// See [Text.maxLines].
  final int? maxLines;

  /// See [Text.softWrap].
  final bool? softWrap;

  /// See [Text.overflow].
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final turned =
        Directionality.of(context) == TextDirection.rtl &&
        // A blank at the start keeps it off what stands before it.
        !words.startsWith(' ') &&
        !cloudyRunsBack(words);
    return Text(
      words,
      key: textKey,
      textDirection: turned ? TextDirection.ltr : null,
      textAlign: turned
          ? switch (textAlign ?? DefaultTextStyle.of(context).textAlign) {
              null || TextAlign.start => TextAlign.right,
              TextAlign.end => TextAlign.left,
              final side => side,
            }
          : textAlign,
      style: style,
      maxLines: maxLines,
      softWrap: softWrap,
      overflow: overflow,
    );
  }
}
