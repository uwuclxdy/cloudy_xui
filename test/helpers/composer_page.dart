// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A page with a typing box at its foot, whose parts a test changes by hand.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/composer_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A page under test. Every field is read again on `change`.
class ComposerPage extends StatefulWidget {
  const ComposerPage({required this.box, super.key});

  final CloudyComposerController box;

  @override
  State<ComposerPage> createState() => ComposerPageState();
}

class ComposerPageState extends State<ComposerPage> {
  List<({String id, String text, List<String> files})> messages = [];
  List<String> files = [];

  /// What a message looks like; null is a plain coloured box.
  Widget Function(String text)? message;

  /// One tool, which gives the box a second row to unfold.
  List<CloudyComposerTool> tools = [
    CloudyComposerTool(label: 'Model', id: 'model', onPressed: () {}),
  ];
  Widget? line;
  CloudyDictation? dictation;
  String? locked;
  VoidCallback? onStop;
  bool sends = true;
  int sent = 0;
  int pagePresses = 0;

  void change(VoidCallback run) => setState(run);

  /// Sends the box as the message [id], its files with it.
  void send(String id) => setState(() {
    sent++;
    messages.add((id: id, text: widget.box.take(id: id), files: files));
    files = [];
  });

  /// The message [id] was refused; answers whether the box took it back.
  bool refuse(String id) {
    final message = messages.firstWhere((m) => m.id == id);
    final back = widget.box.giveBack(message.text, id: id);
    if (back) setState(() => messages.remove(message));
    return back;
  }

  Widget _file(String name, {VoidCallback? onRemove}) => CloudyFlightPlace(
    key: ValueKey(name),
    id: 'file $name',
    child: CloudyAttachmentTile(name: name, onRemove: onRemove),
  );

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, padding) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => pagePresses++,
      child: Align(
        alignment: AlignmentDirectional.topEnd,
        child: SingleChildScrollView(
          padding: padding + const EdgeInsets.only(top: 80),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final m in messages)
                CloudyFlightPlace(
                  key: ValueKey(m.id),
                  id: m.id,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final file in m.files) _file(file),
                      message?.call(m.text) ??
                          ColoredBox(
                            color: const Color(0xFF334455),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(m.text, style: CloudyType.reading),
                            ),
                          ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    foot: CloudyComposer(
      controller: widget.box,
      hint: 'Message',
      tools: tools,
      line: line,
      locked: locked,
      dictation: dictation,
      onStop: onStop,
      attachments: [
        for (final file in files)
          _file(file, onRemove: () => setState(() => files.remove(file))),
      ],
      onSend: sends ? () => send('message $sent') : null,
    ),
  );
}

/// Mounts a [ComposerPage] in a phone-sized window.
Future<ComposerPageState> pumpComposer(
  WidgetTester tester,
  CloudyComposerController box, {
  Size size = const Size(393, 852),
  double scale = 1,
  bool reduce = false,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(CloudyKeyboardWatch.debugForget);
  await tester.pumpWidget(
    CloudyThemeBuilder(
      brightness: Brightness.dark,
      builder: (context, theme) => MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: Directionality(
            textDirection: direction,
            child: CloudyFlight(child: child!),
          ),
        ),
        home: ComposerPage(box: box),
      ),
    ),
  );
  await tester.pump();
  return tester.state<ComposerPageState>(find.byType(ComposerPage));
}

/// Where the typing box stands.
Rect boxOf(WidgetTester tester) => tester.getRect(find.byType(CloudyComposer));

/// Where the first line of the words in the box begins.
Offset wordsAt(WidgetTester tester) => tester
    .state<EditableTextState>(find.byType(EditableText))
    .renderEditable
    .localToGlobal(Offset.zero);

/// Advances [time] in frames of a sixtieth of a second, running [each] after
/// every one.
Future<void> frames(
  WidgetTester tester,
  Duration time, [
  void Function(Duration at)? each,
]) async {
  const step = Duration(microseconds: 16667);
  for (var at = Duration.zero; at < time; at += step) {
    await tester.pump(step);
    each?.call(at + step);
  }
}
