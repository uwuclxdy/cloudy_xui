// CloudyCodeHead: the label strip above block code (components.css
// `.code-head`). Mono 11px 500 in text-4 on the well, a line-soft border on
// every side but the bottom, the top corners at r1. The block below it draws
// its own full border and squares its top corners, so the two read as one
// box.
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The label strip a code block or a log view carries on top: a file name,
/// and the language or exit status pinned to the strip's right.
///
/// ```dart
/// const CloudyCodeHead(fileName: 'deploy.sh', language: 'bash')
/// ```
class CloudyCodeHead extends StatelessWidget {
  /// Constructs a [CloudyCodeHead].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCodeHead({super.key, this.fileName, this.language});

  /// The file name on the strip's left.
  final String? fileName;

  /// The language (or exit status), the strip's trailing slot.
  final String? language;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final style = CloudyType.kbd.copyWith(
      fontWeight: CloudyType.w500,
      height: 1,
      color: p.text4,
    );
    final leading = language == null ? null : fileName;
    return Container(
      key: const ValueKey('cloudyCodeHead'),
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.s4,
        vertical: CloudySpace.s2,
      ),
      decoration: BoxDecoration(
        color: p.well,
        border: Border(
          top: BorderSide(color: p.lineSoft),
          left: BorderSide(color: p.lineSoft),
          right: BorderSide(color: p.lineSoft),
        ),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(CloudyRadii.r1),
        ),
      ),
      // The web's `.code-head > :last-child { margin-left: auto }` pins the
      // last slot (the language, or a lone file name) right; a name too wide
      // for the strip shrinks and wraps while the gap holds and the language
      // keeps its width.
      child: CloudyReadingOrder(
        child: Row(
          spacing: CloudySpace.s3,
          mainAxisAlignment: leading == null
              ? MainAxisAlignment.end
              : MainAxisAlignment.spaceBetween,
          children: [
            if (leading != null) Flexible(child: Text(leading, style: style)),
            if (language != null)
              Text(language!, style: style)
            else if (fileName != null)
              Flexible(child: Text(fileName!, style: style)),
          ],
        ),
      ),
    );
  }
}
