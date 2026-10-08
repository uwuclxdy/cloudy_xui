// CloudyLogView: terminal output (components.css `pre` and ".log-view", the
// scroll-edge fade of "---- Scroll-edge fade ----" and ui.js
// `initScrollFade`). The block-code surface (mono on the well, a line-soft
// border, r1) capped at 30rem, scrolling inside itself and wrapping instead of
// widening the page. The edge that has more content behind it fades out. An
// optional CloudyCodeHead sits flush on top (".code-head + pre"), and the box
// squares its top corners under it.
import 'package:cloudy_xui/src/code_head.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the log view. The text keeps its own line breaks and wraps
/// anywhere a line is longer than the box; past 30rem the box scrolls. A
/// [head] labels it the way a code block's strip does.
///
/// ```dart
/// CloudyLogView(
///   head: const CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
///   text: '14:02:08 build 4812 queued\n14:02:09 build started',
/// )
/// ```
class CloudyLogView extends StatefulWidget {
  /// Constructs a [CloudyLogView].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyLogView({
    required this.text,
    super.key,
    this.scrollFade = true,
    this.head,
  });

  /// The terminal output, lines separated by `\n`.
  final String text;

  /// False is `.no-scroll-fade`: the box scrolls with no edge cue.
  final bool scrollFade;

  /// The label strip on top; the 30rem cap and the edge fade stay on the log.
  final CloudyCodeHead? head;

  @override
  State<CloudyLogView> createState() => _CloudyLogViewState();
}

class _CloudyLogViewState extends State<CloudyLogView> {
  // `max-height: 30rem` under `html { font-size: 16px }` and border-box
  // sizing: the cap holds the border and the padding.
  static const double _maxHeight = 480;

  final GlobalKey _logKey = GlobalKey();

  bool _moreStart = false;
  bool _moreEnd = false;

  // ui.js `initScrollFade`'s sync: more above past 1px of scroll, more below
  // while over 1px is still hidden. Off at rest: both start false and only a
  // measured scroll extent turns either on.
  bool _sync(ScrollMetrics m) {
    final start = m.pixels > 1;
    final end = m.extentAfter > 1;
    if (start != _moreStart || end != _moreEnd) {
      setState(() {
        _moreStart = start;
        _moreEnd = end;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final head = widget.head;
    // Without a head the log is the whole tree, so a tight parent still sizes
    // it; the global key carries the scroller and its position across adding
    // or dropping a head.
    final log = KeyedSubtree(
      key: _logKey,
      child: _log(p, headed: head != null),
    );
    if (head == null) return log;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [head, log],
    );
  }

  Widget _log(CloudyPalette p, {required bool headed}) {
    final box = Container(
      key: const ValueKey('cloudyLogView'),
      constraints: const BoxConstraints(maxHeight: _maxHeight),
      decoration: BoxDecoration(
        color: p.well,
        border: Border.all(color: p.lineSoft),
        borderRadius: headed
            ? const BorderRadius.vertical(
                bottom: Radius.circular(CloudyRadii.r1),
              )
            : CloudyRadii.all,
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _sync(n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _sync(n.metrics),
          child: SingleChildScrollView(
            key: const ValueKey('cloudyLogScroll'),
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.s4,
              vertical: CloudySpace.s3,
            ),
            child: SizedBox(
              width: double.infinity,
              child: SelectionArea(
                child: Text(
                  widget.text,
                  key: const ValueKey('cloudyLogText'),
                  style: CloudyType.code.copyWith(height: 1.5, color: p.text2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!widget.scrollFade) return box;
    // A mask, not a painted ramp: it carries no colour, so it is right on the
    // page, a card and a panel alike. Each window is --space-6 deep and runs
    // from transparent at the box's own edge, border included. The mask stays
    // in the tree at rest, fully opaque, so turning a window on never
    // rebuilds the scroller under it.
    // A closed window is a zero-length ramp: the web's `--fade-start: 0px`.
    final start = _moreStart ? CloudySpace.s6 : 0.0;
    final end = _moreEnd ? CloudySpace.s6 : 0.0;
    return ShaderMask(
      key: const ValueKey('cloudyLogFade'),
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final h = bounds.height;
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // The two ends of the mask's alpha ramp, not a colour choice.
          colors: const [
            Color(0x00000000),
            Color(0xFF000000),
            Color(0xFF000000),
            Color(0x00000000),
          ],
          stops: [0, start / h, 1 - end / h, 1],
        ).createShader(bounds);
      },
      child: box,
    );
  }
}
