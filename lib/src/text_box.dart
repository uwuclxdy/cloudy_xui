// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTextBox: words that are read and copied, not typed. Code lies on the
// tone it has everywhere; other words lie as a quote does, not in the groove of
// a field somebody types in. It is the field's own box and lines around a field
// nobody can type in, so the words are selected as everywhere.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/exact_signs.dart' show CloudyCodeText;
import 'package:cloudy_xui/src/field_box.dart';
import 'package:cloudy_xui/src/field_seat.dart';
import 'package:cloudy_xui/src/growing.dart';
import 'package:cloudy_xui/src/laid_ground.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyFocusRing;
import 'package:cloudy_xui/src/text_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Words to read, select and copy: a message that was not sent, an address, a
/// command.
///
/// ```dart
/// CloudyTextBox(draft, semanticLabel: 'Unsent message')
/// ```
///
/// It takes the height of its words, up to [maxLines]; longer ones scroll
/// inside. Words that change move its height.
class CloudyTextBox extends StatefulWidget {
  /// A box of [text].
  const CloudyTextBox(
    this.text, {
    super.key,
    this.semanticLabel,
    this.maxLines = 8,
    this.code = false,
  });

  /// The words.
  final String text;

  /// What a screen reader calls the box, before the words.
  final String? semanticLabel;

  /// The most lines it shows before the words scroll inside; null for all.
  final int? maxLines;

  /// Whether the words are code: an address, a command, set in mono.
  final bool code;

  @override
  State<CloudyTextBox> createState() => _CloudyTextBoxState();
}

class _CloudyTextBoxState extends State<CloudyTextBox>
    with SingleTickerProviderStateMixin {
  late final _BoxWords _controller = _BoxWords(widget.text);
  final FocusNode _focusNode = FocusNode();
  final CloudyFieldScroll _scroll = CloudyFieldScroll();
  late final CloudyGrowth _growth = CloudyGrowth(context: context, vsync: this);

  // The field this box may show the label and the note of.
  CloudyFieldSeat? _seat;

  @override
  void deactivate() {
    _seat?.leave(this);
    super.deactivate();
  }

  @override
  void didUpdateWidget(CloudyTextBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    // Words that are added to keep what is selected in them.
    final selection = _controller.selection;
    _controller.value = TextEditingValue(
      text: widget.text,
      selection: selection.end <= widget.text.length
          ? selection
          : const TextSelection.collapsed(offset: -1),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scroll.dispose();
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    _controller.written = widget.code ? p.warning : null;
    final fromLeft = widget.code && !CloudyCodeText(widget.text).plain;
    final style = (widget.code ? CloudyType.codeLines : CloudyType.reading)
        .copyWith(color: p.text);
    final line = CloudyTextLine.of(context, style);
    final says = CloudyFieldSay.into(context, this);
    _seat = CloudyFieldSay.seatOf(context);
    final look = CloudyFieldLook.of(
      context,
      CloudyInputPlace.alone,
      line: line.height,
      single: false,
      says: says,
    );
    return Material(
      type: MaterialType.transparency,
      // It draws no caret, so the package's ring says where the keyboard is.
      child: ListenableBuilder(
        listenable: _focusNode,
        builder: (context, box) => cloudyFocusRing(
          focused:
              _focusNode.hasFocus &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional,
          color: p.focusRing,
          radius: CloudyRadii.nested,
          corners: look.corners,
          offset: -2,
          child: box!,
        ),
        child: CloudyFieldBox(
          look: look,
          fill: widget.code ? p.well : cloudyLaidColour(context),
          wrong: says?.words.error != null,
          says: says,
          field: Semantics(
            label: widget.semanticLabel,
            child: CloudyTextLines(
              growth: _growth,
              controller: _controller,
              scroll: _scroll,
              line: line.height,
              pad: EdgeInsets.symmetric(
                horizontal: look.inset,
                vertical: look.above,
              ),
              minLines: 1,
              maxLines: widget.maxLines,
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                readOnly: true,
                showCursor: false,
                contextMenuBuilder: CloudyTextBar.ofField,
                maxLines: null,
                scrollController: _scroll,
                style: style,
                // It keeps its side in an app that reads from the right.
                textDirection: fromLeft ? TextDirection.ltr : null,
                textAlign:
                    fromLeft && Directionality.of(context) == TextDirection.rtl
                    ? TextAlign.right
                    : TextAlign.start,
                decoration: null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The words of a box. A sign of code that is drawn as something else stays the
/// one sign it is in them, so what is selected and copied is the code itself.
class _BoxWords extends TextEditingController {
  _BoxWords(String text) : super(text: text);

  /// The colour of the signs that are written out; null where the words are no
  /// code.
  Color? written;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final code = CloudyCodeText(text);
    if (written == null || code.plain) {
      return super.buildTextSpan(
        context: context,
        withComposing: withComposing,
        style: style,
      );
    }
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (:start, :end, :shown) in code.changed) {
      spans
        ..add(TextSpan(text: text.substring(at, start)))
        ..add(
          _Drawn(
            text.substring(start, end),
            Text(
              shown,
              style: shown.startsWith('<')
                  ? style?.copyWith(color: written)
                  : style,
              textDirection: TextDirection.ltr,
              // What holds it grows it.
              textScaler: TextScaler.noScaling,
            ),
          ),
        );
      // It is one sign long where the word it stands for may be more.
      for (var i = start + 1; i < end; i++) {
        spans.add(const _Drawn('', SizedBox.shrink()));
      }
      at = end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: spans);
  }
}

/// A widget in the place of [text], which a screen reader hears.
class _Drawn extends WidgetSpan {
  const _Drawn(this.text, Widget child)
    : super(
        child: child,
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
      );

  final String text;

  @override
  void computeSemanticsInformation(
    List<InlineSpanSemanticsInformation> collector,
  ) => collector.add(InlineSpanSemanticsInformation(text));
}
