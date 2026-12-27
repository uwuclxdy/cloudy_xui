// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A chat whose words are marked with a finger, and what a finger, the
// clipboard and the bar say of it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// How a [MarksPage] is seen.
typedef MarksLook = ({
  Size size,
  double scale,
  Brightness brightness,
  TextDirection direction,
  TargetPlatform platform,
});

/// A phone, dark, read from the left, on Android.
const MarksLook plainLook = (
  size: Size(393, 852),
  scale: 1,
  brightness: Brightness.dark,
  direction: TextDirection.ltr,
  platform: TargetPlatform.android,
);

/// A page with a head, a chat of [rows] and a typing box.
class MarksPage extends StatefulWidget {
  /// Constructs the page.
  const MarksPage({
    required this.rows,
    super.key,
    this.look = plainLook,
    this.marks = true,
    this.below,
    this.around,
  });

  /// The rows by their ids, oldest first.
  final Map<Object, Widget> rows;

  /// How it is seen.
  final MarksLook look;

  /// See [CloudyChatView.marksWords].
  final bool marks;

  /// See [CloudyChatView.below].
  final Widget? below;

  /// Puts something round the chat.
  final Widget Function(Widget chat)? around;

  @override
  State<MarksPage> createState() => MarksPageState();
}

/// The page, whose rows a test changes.
class MarksPageState extends State<MarksPage> {
  /// The chat's handle.
  final CloudyChatController chat = CloudyChatController();

  /// The rows now.
  late Map<Object, Widget> rows = {...widget.rows};

  /// How often the arrow in the head was pressed.
  int backs = 0;

  /// Changes the rows.
  void change(VoidCallback how) => setState(how);

  @override
  void dispose() {
    chat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ids = [...rows.keys];
    final view = CloudyChatView(
      controller: chat,
      marksWords: widget.marks,
      itemCount: ids.length,
      idAt: (i) => ids[i],
      itemBuilder: (context, i) => rows[ids[i]]!,
      below: widget.below,
    );
    return Column(
      children: [
        TextButton(
          onPressed: () => setState(() => backs++),
          child: const Text('back'),
        ),
        Expanded(child: widget.around?.call(view) ?? view),
        const TextField(),
      ],
    );
  }
}

/// Shows [page] and hands its state.
Future<MarksPageState> showMarks(WidgetTester tester, MarksPage page) async {
  final look = page.look;
  tester.view
    ..physicalSize = look.size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(brightness: look.brightness)
          .copyWith(platform: look.platform),
      home: MediaQuery(
        data: MediaQueryData(
          size: look.size,
          textScaler: TextScaler.linear(look.scale),
        ),
        child: Directionality(
          textDirection: look.direction,
          child: Material(child: page),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state(find.byType(MarksPage));
}

/// What is put on the clipboard from here on.
List<String> hearClipboard(WidgetTester tester) {
  final heard = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        heard.add((call.arguments as Map<Object?, Object?>)['text']! as String);
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return heard;
}

/// Every text there is.
final Finder anyText = find.byWidgetPredicate(
  (widget) => widget is RichText,
  skipOffstage: false,
);

/// The middle of [words], or of their sign number [at], on the screen.
Offset placeOf(WidgetTester tester, String words, {int? at}) {
  for (final element in anyText.evaluate()) {
    final text = element.renderObject! as RenderParagraph;
    final from = text.text
        .toPlainText(includeSemanticsLabels: false)
        .indexOf(words);
    if (from < 0) continue;
    final boxes = text.getBoxesForSelection(
      TextSelection(
        baseOffset: from + (at ?? 0),
        extentOffset: at == null ? from + words.length : from + at + 1,
      ),
    );
    return text.localToGlobal(boxes.first.toRect().center);
  }
  throw StateError('No text says "$words".');
}

/// Rests a finger at [place] until it has marked, and lifts it.
Future<void> longPress(WidgetTester tester, Offset place) async {
  final finger = await tester.startGesture(place);
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 20));
  await finger.up();
  await tester.pumpAndSettle();
}

/// The bar's entry [name], once it can be pressed.
Finder barEntry(String name) => find.text(name).hitTestable();
