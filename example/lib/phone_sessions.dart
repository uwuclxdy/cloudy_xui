// The phone look on real screens: a list of sessions, a chat that grows out of
// its row (phone_chat.dart) and settings that come in from the side
// (phone_settings.dart), put together from the package's public classes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/phone_chat.dart';
import 'package:cloudy_xui_example/phone_data.dart';
import 'package:cloudy_xui_example/phone_parts.dart';
import 'package:cloudy_xui_example/phone_settings.dart';
import 'package:material_ui/material_ui.dart';

/// The phone screens as an app of their own.
class PhoneApp extends StatelessWidget {
  /// Constructs the app.
  const PhoneApp({super.key, this.dark = true});

  /// Whether it wears the dark theme.
  final bool dark;

  @override
  Widget build(BuildContext context) => CloudyThemeBuilder(
    brightness: dark ? Brightness.dark : Brightness.light,
    builder: (context, theme) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'cloudy_xui phone',
      theme: theme,
      home: const SessionsPage(),
    ),
  );
}

/// The list of sessions.
class SessionsPage extends StatefulWidget {
  /// Constructs the page.
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CloudyScreen(
      head: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: CloudySpace.text,
          end: CloudySpace.nested,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Sessions',
                  style: CloudyType.title.copyWith(color: p.text),
                ),
              ),
            ),
            IconPress(
              label: 'Settings',
              icon: CloudyIcons.settings,
              onPressed: () => Navigator.push(
                context,
                CloudyPageRoute<void>(builder: (_) => const SettingsPage()),
              ),
            ),
          ],
        ),
      ),
      body: (context, padding) => ValueListenableBuilder(
        valueListenable: _search,
        builder: (context, search, _) => _SessionList(
          search: search.text.trim().toLowerCase(),
          padding: padding,
        ),
      ),
      foot: _Foot(search: _search),
    );
  }
}

class _SessionList extends StatelessWidget {
  const _SessionList({required this.search, required this.padding});

  final String search;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final s in sessions)
        if (s.name.toLowerCase().contains(search)) s,
    ];
    if (found.isEmpty) {
      return Center(
        child: Text(
          'No session found.',
          style: CloudyType.reading.copyWith(color: paletteOf(context).text4),
        ),
      );
    }
    final done = [
      for (final s in found)
        if (s.state == SessionState.done) s,
    ];
    // Sessions of one tone that follow each other share a block.
    final blocks = <List<Session>>[];
    for (final s in found) {
      if (s.state == SessionState.done) continue;
      if (blocks.isNotEmpty && blocks.last.last.state == s.state) {
        blocks.last.add(s);
      } else {
        blocks.add([s]);
      }
    }
    return ListView(
      padding: padding,
      children: [
        for (final block in blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: CloudySpace.between),
            child: CloudyBlock(
              tone: block.first.state.tone,
              children: [
                for (final s in block) SessionRow(s, key: ValueKey(s.id)),
              ],
            ),
          ),
        for (final s in done) SessionRow(s, key: ValueKey(s.id)),
      ],
    );
  }
}

/// The row of a session; its chat grows out of it.
class SessionRow extends StatelessWidget {
  /// Constructs the row.
  const SessionRow(this.session, {super.key});

  /// The session.
  final Session session;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = session;
    final note = CloudyType.note.copyWith(color: p.text4);
    final story = s.state != SessionState.done;
    return CloudyPart.pressable(
      id: s.id,
      onPressed: () => Navigator.push(
        context,
        CloudyPageRoute<void>(
          from: s.id,
          builder: (_) => ChatPage(session: s),
        ),
      ),
      semanticLabel: s.spoken,
      minHeight: story ? CloudyControls.rowStory : CloudyControls.rowNamed,
      padding: story
          ? const EdgeInsetsDirectional.fromSTEB(12, 10, 14, 12)
          : const EdgeInsetsDirectional.fromSTEB(12, 8, 14, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          _FirstLine(
            child: CloudyTraveller(tag: 'mark', child: SessionMark(s.state)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  spacing: CloudySpace.inset,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        heightFactor: 1,
                        child: CloudyTraveller(
                          tag: 'name',
                          child: SessionName(s.name),
                        ),
                      ),
                    ),
                    Text(s.when, style: note),
                  ],
                ),
                if (story) ...[
                  Text(
                    s.note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: note,
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: story
                          ? SessionFacts(s)
                          : Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: s.project,
                                    style: CloudyType.group,
                                  ),
                                  TextSpan(text: '  ${s.note}'),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: note,
                            ),
                    ),
                    ContextRing(s.used),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Centres a mark on the first line of a name, at any text size.
class _FirstLine extends StatelessWidget {
  const _FirstLine({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height:
        MediaQuery.textScalerOf(context).scale(CloudyType.name.fontSize!) *
        CloudyType.name.height!,
    child: Center(widthFactor: 1, child: child),
  );
}

/// A session's name, the same in its row and in its chat.
class SessionName extends StatelessWidget {
  /// Constructs the name.
  const SessionName(this.name, {super.key});

  /// The name.
  final String name;

  @override
  Widget build(BuildContext context) => Text(
    name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: CloudyType.name.copyWith(color: paletteOf(context).text),
  );
}

/// The line of facts under a name: the project, the computer, the beads.
class SessionFacts extends StatelessWidget {
  /// Constructs the line for [session].
  const SessionFacts(this.session, {super.key});

  /// The session.
  final Session session;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = session;
    final style = CloudyType.note.copyWith(color: p.text4);
    return Row(
      spacing: 8,
      children: [
        Flexible(
          child: Text(
            s.project,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CloudyType.group.copyWith(color: p.text3),
          ),
        ),
        if (s.computer case final computer?)
          Flexible(
            child: Text(
              computer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        if (s.steps > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2),
            child: Beads(
              count: s.steps,
              done: s.stepsDone,
              color: switch (s.state) {
                SessionState.asks => p.warning,
                SessionState.stopped => p.danger,
                _ => p.accent,
              },
            ),
          ),
      ],
    );
  }
}

/// The search and the way to a new session, on one block.
class _Foot extends StatelessWidget {
  const _Foot({required this.search});

  final TextEditingController search;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CloudyBlock(
      children: [
        CloudyPart(
          minHeight: CloudyControls.head,
          padding: const EdgeInsetsDirectional.fromSTEB(13, 6, 6, 6),
          child: Row(
            spacing: 10,
            children: [
              IconTheme(
                data: IconThemeData(color: p.text4, size: 18),
                child: const CloudyIcon(CloudyIcons.search),
              ),
              Expanded(
                child: BareField(
                  controller: search,
                  label: 'Search',
                  hint: 'Search',
                ),
              ),
              CloudyPressable(
                onPressed: () => Navigator.push(
                  context,
                  CloudyPageRoute<void>(builder: (_) => const ChatPage()),
                ),
                semanticLabel: 'New session',
                fill: p.eye,
                pressedFill: CloudyMix.tint(p.inkOnEye, 0.14, p.eye, p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 9,
                    children: [
                      IconTheme(
                        data: IconThemeData(color: p.inkOnEye, size: 16),
                        child: const CloudyIcon(CloudyIcons.plus),
                      ),
                      Text(
                        'New session',
                        maxLines: 1,
                        style: CloudyType.row.copyWith(
                          color: p.inkOnEye,
                          fontWeight: CloudyType.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
