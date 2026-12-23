// The chat of a session: it grows out of the session's row and closes back
// into it. The name and the mark travel; the typing box goes with the page's
// lower edge.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/phone_data.dart';
import 'package:cloudy_xui_example/phone_parts.dart';
import 'package:cloudy_xui_example/phone_sessions.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One chat; with no [session], a new one.
class ChatPage extends StatefulWidget {
  /// Constructs the page.
  const ChatPage({super.key, this.session});

  /// The session; null before its first message.
  final Session? session;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _text = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late final List<Turn> _turns = [
    if (widget.session case final session?) ...chatOf(session),
  ];

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    setState(() => _turns.add(Said(text)));
    _text.clear();
    _toEnd();
  }

  void _toEnd() {
    if (cloudyReduceMotion(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: CloudyMotion.toEnd,
        curve: CloudyMotion.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final session = widget.session;
    return CloudyScreen(
      head: Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, end: 20),
        child: Row(
          children: [
            IconPress(
              label: 'Back',
              icon: CloudyIcons.arrowLeft,
              onPressed: () => Navigator.maybePop(context),
            ),
            const SizedBox(width: 4),
            if (session == null)
              Expanded(
                child: Semantics(
                  header: true,
                  child: const SessionName('New session'),
                ),
              )
            else ...[
              CloudyTraveller(tag: 'mark', child: SessionMark(session.state)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: CloudyTraveller(
                        tag: 'name',
                        child: SessionName(session.name),
                      ),
                    ),
                    SessionFacts(session),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                label: 'Context ${(session.used * 100).round()}%',
                child: ContextRing(session.used, size: 20),
              ),
            ],
          ],
        ),
      ),
      body: (context, padding) => _turns.isEmpty
          ? const SizedBox.shrink()
          : Align(
              alignment: Alignment.topCenter,
              child: ListView.builder(
                controller: _scroll,
                reverse: true,
                shrinkWrap: true,
                padding: padding + const EdgeInsets.only(top: 4, bottom: 2),
                itemCount: _turns.length,
                itemBuilder: (context, i) {
                  final at = _turns.length - 1 - i;
                  final turn = _turns[at];
                  final before = at == 0 ? null : _turns[at - 1];
                  return Padding(
                    key: ValueKey(at),
                    padding: EdgeInsets.only(
                      top: before == null
                          ? 0
                          : turn is Said || before is Said
                          ? CloudySpace.speaker
                          : CloudySpace.part,
                    ),
                    child: _TurnView(turn),
                  );
                },
              ),
            ),
      foot: CloudyBlock(
        children: [
          CloudyPart(
            minHeight: CloudyControls.head,
            padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 6, 6),
            child: Row(
              children: [
                IconPress(
                  id: 'attach',
                  size: CloudyControls.button,
                  label: 'Attach',
                  icon: CloudyIcons.plus,
                  onPressed: () => Navigator.push(
                    context,
                    CloudyPanelRoute<void>(
                      from: 'attach',
                      semanticLabel: 'Attach',
                      builder: (_) => const _AttachMenu(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: BareField(
                    controller: _text,
                    label: 'Message',
                    hint: 'Message',
                    onSubmitted: (_) => _send(),
                  ),
                ),
                IconPress(
                  size: CloudyControls.button,
                  label: 'Speak',
                  glyph: microphone,
                  onPressed: () {},
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder(
                  valueListenable: _text,
                  builder: (context, value, _) {
                    final full = value.text.trim().isNotEmpty;
                    return IconPress(
                      size: CloudyControls.button,
                      label: 'Send',
                      icon: CloudyIcons.arrowUp,
                      onPressed: full ? _send : null,
                      fill: full ? p.eye : p.surface2,
                      pressedFill: full
                          ? CloudyMix.tint(p.inkOnEye, 0.14, p.eye, p)
                          : null,
                      color: full ? p.inkOnEye : p.textDisabled,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What `+` opens.
class _AttachMenu extends StatelessWidget {
  const _AttachMenu();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _entry(context, 'Files', const CloudyIcon(CloudyIcons.file)),
      _entry(
        context,
        'Photos',
        CustomPaint(
          size: const Size.square(18),
          painter: photo(paletteOf(context).text3),
        ),
      ),
    ],
  );

  Widget _entry(BuildContext context, String label, Widget icon) {
    final p = paletteOf(context);
    return CloudyPart.pressable(
      onPressed: () => Navigator.pop(context),
      semanticLabel: label,
      autofocus: label == 'Files',
      child: Row(
        spacing: 12,
        children: [
          IconTheme(
            data: IconThemeData(color: p.text3, size: 18),
            child: icon,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Text(
                label,
                maxLines: 1,
                style: CloudyType.row.copyWith(color: p.text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView(this.turn);

  final Turn turn;

  @override
  Widget build(BuildContext context) => switch (turn) {
    final Said said => _SaidView(said),
    final Answered answered => Padding(
      padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
      child: Text(answered.text, style: CloudyType.reading),
    ),
    final Steps steps => _StepsView(steps),
    final Code code => _CodeView(code),
    final Question question => _QuestionView(question),
  };
}

/// What the person said: from the right, one corner cut toward them.
class _SaidView extends StatelessWidget {
  const _SaidView(this.said);

  final Said said;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerEnd,
    widthFactor: 0.855,
    child: Align(
      alignment: AlignmentDirectional.centerEnd,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paletteOf(context).said,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(CloudyRadii.message),
            topEnd: Radius.circular(CloudyRadii.message),
            bottomStart: Radius.circular(CloudyRadii.message),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Text(said.text, style: CloudyType.reading),
        ),
      ),
    ),
  );
}

/// The steps of an answer: one line, and each of them once it is unfolded.
class _StepsView extends StatefulWidget {
  const _StepsView(this.steps);

  final Steps steps;

  @override
  State<_StepsView> createState() => _StepsViewState();
}

class _StepsViewState extends State<_StepsView> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final steps = widget.steps;
    return CloudyBlock(
      children: [
        CloudyPart.pressable(
          onPressed: () => setState(() => _open = !_open),
          semanticLabel: steps.last,
          expanded: _open,
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 16, 8),
          child: CloudyGlideBuilder(
            to: _open ? 1 : 0,
            child: Text(
              steps.last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CloudyType.reading.copyWith(
                color: steps.running ? p.text : p.text2,
              ),
            ),
            builder: (context, open, name) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    for (final icon in steps.icons)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 7),
                        child: IconTheme(
                          data: IconThemeData(color: p.text4, size: 16),
                          child: CloudyIcon(icon),
                        ),
                      ),
                    if (steps.running)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 1,
                          end: 10,
                        ),
                        child: RunningDot(color: p.accent, size: 11),
                      ),
                    const SizedBox(width: 3),
                    Expanded(child: name!),
                    Transform.scale(
                      scaleY: 1 - 2 * open,
                      child: IconTheme(
                        data: IconThemeData(color: p.text4, size: 12),
                        child: const CloudyIcon(CloudyIcons.chevronDown),
                      ),
                    ),
                  ],
                ),
                Fold(
                  open: open,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        for (final line in steps.lines)
                          Text(
                            line,
                            style: CloudyType.note.copyWith(color: p.text4),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// [child] shown by [open] of its height, from its top.
class Fold extends StatelessWidget {
  /// Constructs the fold.
  const Fold({required this.open, required this.child, super.key});

  /// 0 to 1.
  final double open;

  /// What folds.
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: open.clamp(0.0, 1.0),
      child: Opacity(opacity: open.clamp(0.0, 1.0), child: child),
    ),
  );
}

/// A file on the lowest tone.
class _CodeView extends StatelessWidget {
  const _CodeView(this.code);

  final Code code;

  static final RegExp _words = RegExp(
    r"('[^']*')|\b(export|function|return|const)\b",
  );

  List<TextSpan> _line(String line, CloudyPalette p) {
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in _words.allMatches(line)) {
      spans
        ..add(TextSpan(text: line.substring(at, m.start)))
        ..add(
          TextSpan(
            text: m[0],
            style: TextStyle(color: m[1] == null ? p.accentText : p.success),
          ),
        );
      at = m.end;
    }
    return spans..add(TextSpan(text: line.substring(at)));
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: CloudyRadii.allBlock,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: CloudyControls.row),
            child: Row(
              children: [
                const SizedBox(width: 12),
                IconTheme(
                  data: IconThemeData(color: p.text4, size: 14),
                  child: const CloudyIcon(CloudyIcons.file),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    code.file,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CloudyType.group.copyWith(color: p.text3),
                  ),
                ),
                IconPress(
                  label: 'Copy',
                  icon: CloudyIcons.copy,
                  iconSize: 16,
                  pressedFill: p.surface1,
                  color: p.text4,
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: code.lines.join('\n')),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (i, line) in code.lines.indexed) ...[
                    if (i > 0) const TextSpan(text: '\n'),
                    ..._line(line, p),
                  ],
                ],
              ),
              softWrap: false,
              style: CloudyType.codeLines.copyWith(color: p.text2),
            ),
          ),
        ],
      ),
    );
  }
}

/// A question: a block while it can be answered, plain text once it is. The
/// picked answer stays, the others fold away.
class _QuestionView extends StatefulWidget {
  const _QuestionView(this.question);

  final Question question;

  @override
  State<_QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<_QuestionView> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final question = widget.question;
    final name = Text(
      question.text,
      style: CloudyType.name.copyWith(color: p.text),
    );
    if (_picked case final picked?) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            name,
            Row(
              spacing: 8,
              children: [
                IconTheme(
                  data: IconThemeData(color: p.text4, size: 16),
                  child: const CloudyIcon(CloudyIcons.check),
                ),
                Expanded(
                  child: Text(
                    question.answers[picked].$1,
                    style: CloudyType.reading,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return CloudyBlock(
      tone: CloudyTone.needsYou,
      children: [
        CloudyPart(
          padding: const EdgeInsets.all(CloudySpace.nested),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 11),
                child: name,
              ),
              CloudyBlock(
                children: [
                  for (final (i, (answer, note)) in question.answers.indexed)
                    CloudyPart.pressable(
                      onPressed: () => setState(() => _picked = i),
                      semanticLabel: '$answer, $note',
                      minHeight: CloudyControls.rowAnswer,
                      padding: const EdgeInsets.symmetric(
                        horizontal: CloudySpace.inset,
                        vertical: 7.5,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            answer,
                            style: CloudyType.row.copyWith(color: p.text),
                          ),
                          Text(
                            note,
                            style: CloudyType.note.copyWith(color: p.text4),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
