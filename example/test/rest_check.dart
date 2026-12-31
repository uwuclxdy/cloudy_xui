// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A page stands after somebody has used it as it stands opened anew, and what a
// step sets moving goes straight to its new place. Every page the gallery lists
// is walked through twice, pressed, written in and scrolled until nothing is
// new: that takes a quarter of an hour, so the file has no `_test` in its name
// and runs only when it is named: `flutter test test/rest_check.dart`.
//
// `--dart-define=NARROW=true` runs it on a small phone with large text, light
// and from right to left; `--dart-define=PAGE=chat,app` on some pages alone;
// `--dart-define=FINDINGS=<folder>` writes what was found there, with pictures,
// and the distances between neighbours.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui_example/app/voice.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/show_typing.dart' show AttachButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/drawn_things.dart';
import 'helpers/gallery_walk.dart';
import 'helpers/neighbours.dart';
import 'helpers/page_watch.dart';
import 'helpers/used_and_anew.dart';

const bool _narrow = bool.fromEnvironment('NARROW');
const String _pages = String.fromEnvironment('PAGE');
const String _folder = String.fromEnvironment('FINDINGS');

/// Both walks alike: nothing may differ then.
const bool _alike = bool.fromEnvironment('ALIKE');

void main() {
  setUpAll(loadPackageFonts);

  testWidgets('a page that was used stands as the same page opened anew', (
    tester,
  ) async {
    final found = await _found(tester);
    final left = found.where((one) => one.one.form == Fault.leftover).toList();
    expect([..._broken, ...left], isEmpty, reason: left.join('\n'));
  }, timeout: Timeout.none);

  testWidgets('what a step sets moving goes straight to its place', (
    tester,
  ) async {
    final found = await _found(tester);
    final moves = found.where((one) => one.one.form != Fault.leftover).toList();
    expect(moves, isEmpty, reason: moves.join('\n'));
  }, timeout: Timeout.none);
}

/// A finding, and every step of its page that shows it.
class _Finding {
  _Finding(this.page, this.one, Rest rest)
    : doing = rest.doing.says,
      sizes = {rest.step: one.size};

  final String page;
  final Found one;
  final String doing;

  /// How far off it was at each step.
  final Map<int, double> sizes;

  /// Its picture, where pictures are drawn.
  String file = '';

  /// What makes two of them one.
  Object get key => (
    page,
    one.form,
    one.who,
    // What stands elsewhere in a list does so by another way at each step.
    one.form == Fault.leftover ? one.what.split(' ').first : one.says,
    one.form == Fault.leftover ? 0 : one.size.round(),
  );

  @override
  String toString() {
    final says = one.says.replaceAll('\n', ' ');
    final short = says.length > 40 ? '${says.substring(0, 40)}...' : says;
    return [
      one.form.name,
      page,
      [
        for (final MapEntry(key: step, value: size) in sizes.entries)
          sizes.length == 1 ? '$step' : '$step: ${size.toStringAsFixed(1)}',
      ].join(', '),
      doing,
      '${short.isEmpty ? '' : '"$short" in '}${one.who}',
      '${one.what}${one.others == 0 ? '' : ', and ${one.others} more'}',
      'picture ${one.at}',
      if (file.isNotEmpty) file,
    ].join(' | ');
  }
}

// Both tests ask the same walk.
Map<Object, _Finding>? _all;
bool _ended = false;

/// What kept a page from being walked through, or compared, to its end.
final List<String> _broken = [];

Future<List<_Finding>> _found(WidgetTester tester) async {
  if (_all case final all?) {
    if (!_ended) fail('The walk broke off in the test before this one.');
    return [...all.values];
  }
  final all = _all = <Object, _Finding>{};

  // Whether nothing like it was found on its page yet.
  _Finding? add(String page, Rest rest, Found one) {
    final finding = _Finding(page, one, rest);
    final known = all[finding.key];
    if (known == null) return all[finding.key] = finding;
    known.sizes[rest.step] = one.size;
    return null;
  }

  final watch = Watch(tester, Makers.read());
  final phone = Phone(tester);
  final near = Neighbours(watch.makers);
  final book = _folder.isEmpty ? null : _Book(tester, Directory(_folder));
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  tester.platformDispatcher
    ..textScaleFactorTestValue = _narrow ? 1.3 : 1.0
    ..platformBrightnessTestValue = _narrow
        ? Brightness.light
        : Brightness.dark;

  Future<void> open() async {
    // What a page began may still wait for its answer.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
    _forget();
    phone.set(_narrow ? const Size(360, 740) : const Size(393, 852));
    await tester.pumpWidget(_narrow ? const _Mirrored() : const GalleryApp());
    for (var i = 0; i < 60; i++) {
      await phone.next();
    }
  }

  await open();
  final pages = [for (final row in tester.widgetList(galleryRows)) row.key!];
  expect(pages, isNotEmpty);
  final only = _pages.isEmpty ? null : _pages.split(',').toSet();
  for (final page in pages) {
    final clock = Stopwatch()..start();
    late final UsedWalk used;
    used = UsedWalk(
      tester,
      page,
      watch: watch,
      phone: phone,
      keepsPictures: book != null,
      onStep: (rest, moments) async {
        book?.step(used.name, rest);
        final moves = watch.movement(
          moments,
          scrolled: rest.doing.says.startsWith('scrolled'),
        );
        for (final one in moves) {
          final fresh = add(used.name, rest, one);
          if (fresh == null || book == null) continue;
          fresh.file = await book.moved(used.name, rest, one, moments);
        }
        if (rest.quiet) near.read(tester, used.name);
        final kept = {for (final rest in used.rests) ?rest.image};
        for (final moment in moments) {
          if (moment.image case final image? when kept.add(image)) {
            image.dispose();
          }
        }
      },
    );
    if (only != null && !only.contains(used.name)) continue;
    debugOnRebuildDirtyWidget = (element, _) => used.built(element);
    try {
      await open();
      await used.run();
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    final walked = clock.elapsed;
    final anew = AnewWalk(
      tester,
      page,
      watch: watch,
      phone: phone,
      used: used.rests,
      open: open,
      mounts: !_alike,
    );
    debugOnRebuildDirtyWidget = (element, _) => anew.built(element);
    try {
      await anew.follow((rest, found, image) async {
        for (final one in found) {
          final fresh = add(used.name, rest, one);
          if (fresh == null || book == null) continue;
          fresh.file = await book.left(used.name, rest, one, image!);
        }
        image?.dispose();
      }, keepsPictures: book != null);
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    for (final image in {for (final rest in used.rests) ?rest.image}) {
      image.dispose();
    }
    debugPrint(
      '${used.name}: ${used.steps} steps, ${anew.compared} compared, '
      '${anew.shut.length} with something open that is shut anew, '
      '${anew.restarts} times from the start, '
      '${walked.inSeconds} s and ${(clock.elapsed - walked).inSeconds} s',
    );
    for (final one in [...anew.left, ...anew.parted]) {
      debugPrint('  $one');
    }
    _broken.addAll([...used.failures, ...anew.broken]);
    if (used.steps < 2) _broken.add('${used.name}: nothing could be pressed');
    if (anew.compared == 0) _broken.add('${used.name}: nothing was compared');
    for (final one in [...used.failures, ...anew.broken]) {
      debugPrint('  $one');
    }
    book?.write(all.values, near.table());
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
  _ended = true;
  return [...all.values];
}

/// Puts back what the example keeps from one start to the next: which file is
/// picked, what is said, which voice is on the phone.
void _forget() {
  Recogniser.next = 0;
  for (final voice in VoiceModels.phone.rows) {
    voice.onDelete?.call();
  }
  var picked = -1;
  final add = AttachButton(
    onFile: (file) => picked = int.parse(file.id.split(' ').last),
  );
  final BuildContext nowhere = SizedBox().createElement();
  final button = (add.build(nowhere) as CloudyUnavailable).child;
  final menu = (button as CloudyButton).menu!;
  // Files and photos come round together after this many.
  while ((picked + 1) % 6 != 0 || picked < 0) {
    (menu.first as CloudyMenuItem).onPressed!();
  }
}

/// The gallery for people who read from right to left.
class _Mirrored extends StatefulWidget {
  const _Mirrored();

  @override
  State<_Mirrored> createState() => _MirroredState();
}

class _MirroredState extends State<_Mirrored> {
  bool _dark = false;

  @override
  Widget build(BuildContext context) => CloudyThemeBuilder(
    brightness: _dark ? Brightness.dark : Brightness.light,
    builder: (context, theme) => GalleryTheme(
      dark: _dark,
      onToggle: () => setState(() => _dark = !_dark),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: CloudyToastStack(child: CloudyFlight(child: child!)),
        ),
        home: const GalleryHome(),
      ),
    ),
  );
}

/// Writes down what was found, each with a picture.
class _Book {
  _Book(this.tester, this.folder) {
    folder.createSync(recursive: true);
  }

  final WidgetTester tester;
  final Directory folder;
  final List<String> _files = [];

  static const ui.Color _used = ui.Color(0xFFFF3B6B);
  static const ui.Color _anew = ui.Color(0xFF35D07F);

  /// What was done on [page].
  void step(String page, Rest rest) {
    final Rest(:step, :doing, :pictures, :quiet) = rest;
    File('${folder.path}/steps.txt').writeAsStringSync(
      '$page | $step | ${doing.says.replaceAll('\n', ' ')} | '
      '$pictures pictures${quiet ? '' : ' | not at rest'}\n',
      mode: FileMode.append,
    );
  }

  void write(Iterable<_Finding> all, String distances) {
    File('${folder.path}/findings.txt')
        .writeAsStringSync('${all.join('\n')}\n');
    // From picture to picture, `-` where it cannot be seen.
    File('${folder.path}/ways.txt').writeAsStringSync(
      [
        for (final _Finding(:file, :one) in all)
          if (one.way.isNotEmpty)
            '$file: ${one.way.map((at) => at?.toStringAsFixed(1) ?? '-').join(' ')}\n',
      ].join(),
    );
    File('${folder.path}/distances.md').writeAsStringSync('$distances\n');
  }

  Future<String> left(String page, Rest rest, Found one, ui.Image anew) =>
      _sheet('$page-${rest.step}-leftover', [
        (rest.image!, one.places, 'used', _used),
        (anew, one.anew, 'anew', _anew),
      ]);

  Future<String> moved(
    String page,
    Rest rest,
    Found one,
    List<Moment> moments,
  ) {
    // The pictures round the moment, then every third one, and the last.
    final shown = <int>{
      0,
      for (var i = one.at - 3; i <= one.at + 3; i++) i,
      for (var i = one.at + 6; i <= one.at + 18; i += 6) i,
      moments.length - 1,
    }.where((i) => i >= 0 && i < moments.length);
    return _sheet('$page-${rest.step}-${one.form.name}', [
      for (final i in shown)
        (
          moments[i].image!,
          i == one.at ? one.places : const [],
          '$i: ${i * 16} ms',
          _used,
        ),
    ]);
  }

  Future<String> _sheet(
    String name,
    List<(ui.Image, List<Rect>, String, ui.Color)> pictures,
  ) async {
    var file = '$name.png';
    for (var i = 2; _files.contains(file); i++) {
      file = '$name-$i.png';
    }
    _files.add(file);
    const line = 22.0;
    final small = pictures.length > 2 ? 0.5 : 1.0;
    final wide = pictures.first.$1.width * small + 6;
    final high = pictures.first.$1.height * small + line;
    final across = math.min(pictures.length, 7);
    final rows = (pictures.length / across).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(const ui.Color(0xFF404040), BlendMode.src);
    for (final (i, (image, places, says, colour)) in pictures.indexed) {
      canvas
        ..save()
        ..translate(i % across * wide, i ~/ across * high);
      TextPainter(
          text: TextSpan(
            text: says,
            style: const TextStyle(
              fontFamily: 'packages/cloudy_xui/Onest',
              fontSize: 14,
            ),
          ),
          textDirection: TextDirection.ltr,
        )
        ..layout()
        ..paint(canvas, const Offset(4, 2));
      canvas
        ..translate(0, line)
        ..scale(small)
        ..drawImage(
          image,
          Offset.zero,
          Paint()..filterQuality = FilterQuality.medium,
        );
      for (final place in places) {
        canvas.drawRect(
          place.inflate(2),
          Paint()
            ..color = colour
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      canvas.restore();
    }
    final sheet = recorder.endRecording();
    await tester.runAsync(() async {
      final image = await sheet.toImage(
        (wide * across).ceil(),
        (high * rows).ceil(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${folder.path}/$file').writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
    sheet.dispose();
    return file;
  }
}
