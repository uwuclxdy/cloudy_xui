// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCopyChip's failed write: the field takes a void or a Future, null
// still disables, a throwing or failing write shows the web's failed beat
// (the error glyph in danger, "Couldn't copy", the check's fade and pop and
// the same 1200ms hold), and a press keeps its own outcome through any
// rebuild while its write is pending. `danger` on `well` clears the 3:1
// graphics floor in both themes, and a failed write goes to the developer log.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/copy_chip.dart';

const String _host = 'box.example.ts.net:8443';

/// The web's failed label (`initCodeCopy`'s "Couldn't copy").
const String _couldntCopy = "Couldn't copy";

/// The chip on a page, at [brightness].
Widget _chipApp(Widget child, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness)
          .copyWith(platform: TargetPlatform.macOS),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: child,
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a null onCopy disables the chip', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _chipApp(const CloudyCopyChip(value: _host, onCopy: null)),
    );
    final data = tester.getSemantics(copyChipFinder).getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.check), findsNothing);
    handle.dispose();
  });

  testWidgets('an async write shows the check when its future completes', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: copy)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 1);
    // A pending write shows nothing of its own and starts no hold.
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.check), findsNothing);
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    await tester.pump(const Duration(milliseconds: 1300));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.check), findsNothing);
    // Its completion starts the 1200ms hold: the check, then the rest glyph.
    write.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.copy), findsNothing);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(milliseconds: 1199));
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    handle.dispose();
  });

  testWidgets('a synchronous future settles on the press', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(
          value: _host,
          onCopy: () => SynchronousFuture<void>(null),
        ),
      ),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(seconds: 2));
    handle.dispose();
  });

  testWidgets('a write that throws shows the error glyph in danger', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final reports = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(
          value: _host,
          onCopy: () => throw StateError('clipboard refused'),
        ),
      ),
    );
    // The binding's handler comes back before any assertion: a failed expect
    // is itself reported through FlutterError.
    FlutterError.onError = reports.add;
    await tester.tap(copyChipFinder);
    await tester.pump();
    FlutterError.onError = previous;
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.check), findsNothing);
    expect(copyChipIcon(CloudyIcons.copy), findsNothing);
    expect(tester.getSemantics(copyChipFinder).label, _couldntCopy);
    // The glyph turns danger once the tint settles.
    await tester.pump(CloudyMotion.tint);
    expect(
      IconTheme.of(tester.element(copyChipIcon(CloudyIcons.error))).color,
      cloudyMocha.danger,
    );
    // The hold is the code block's 1200ms, then the copy glyph and rest label.
    await tester.pump(
      const Duration(milliseconds: 1200) -
          CloudyMotion.tint -
          const Duration(milliseconds: 1),
    );
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    await tester.pumpAndSettle();
    expect(reports, isEmpty, reason: "the failure is the chip's to show");
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('an async write that fails shows the failed beat', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => write.future)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.check), findsNothing);
    expect(tester.getSemantics(copyChipFinder).label, _couldntCopy);
    await tester.pump(const Duration(milliseconds: 1201));
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.error), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a pending write refuses a tap, Enter and Space', (tester) async {
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: copy)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(copies, 1);
    // While the write is pending, a tap, Enter and Space run nothing.
    await tester.tap(copyChipFinder);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(copies, 1);
    // Once it settles, the next tap copies, and Space still does.
    write.complete();
    await tester.pump();
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(copies, 3);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a copy inside the beat restarts the 1200ms hold', (
    tester,
  ) async {
    var copies = 0;
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => copies++)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 1);
    await tester.pump(const Duration(milliseconds: 900));
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 2);
    // The hold restarts at the second copy: the first would end 300ms in.
    await tester.pump(const Duration(milliseconds: 1199));
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a chip disposed while a write is pending settles silently', (
    tester,
  ) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => write.future)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(const SizedBox());
    write.completeError(StateError('clipboard refused'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a successful settle after dispose shows nothing', (
    tester,
  ) async {
    final write = Completer<void>();
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => write.future)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(const SizedBox());
    write.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a write that never settles keeps refusing', (tester) async {
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: copy)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 1);
    // A minute later the write still holds the press.
    await tester.pump(const Duration(seconds: 60));
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 1);
  });

  testWidgets('a rebuild with another onCopy keeps the old failed write', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final first = Completer<void>();
    var secondCopies = 0;
    Widget build(FutureOr<void> Function() write) =>
        _chipApp(CloudyCopyChip(value: _host, onCopy: write));
    await tester.pumpWidget(build(() => first.future));
    await tester.tap(copyChipFinder);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(build(() => secondCopies++));
    // The old write is still pending: the rebuilt chip's press runs nothing.
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(secondCopies, 0);
    first.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    // The outcome belongs to the press that started the write.
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, _couldntCopy);
    // The settle frees the press: the new writer copies and shows its check.
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(secondCopies, 1);
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a rebuild with another onCopy keeps the old completed write', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final first = Completer<void>();
    Widget build(FutureOr<void> Function() write) =>
        _chipApp(CloudyCopyChip(value: _host, onCopy: write));
    await tester.pumpWidget(build(() => first.future));
    await tester.tap(copyChipFinder);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(build(() {}));
    first.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(seconds: 2));
    handle.dispose();
  });

  testWidgets('a value or copyLabel change keeps the pending write', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    Widget build({required String value, required String label}) =>
        _chipApp(CloudyCopyChip(value: value, copyLabel: label, onCopy: copy));
    await tester.pumpWidget(build(value: _host, label: 'Copy'));
    await tester.tap(copyChipFinder);
    await tester.pump();
    await tester.pumpWidget(build(value: 'nas.lan:8443', label: 'Copy host'));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).value, 'nas.lan:8443');
    write.complete();
    await tester.pump();
    await tester.pump();
    expect(copies, 1);
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(seconds: 2));
    expect(tester.getSemantics(copyChipFinder).label, 'Copy host');
    handle.dispose();
  });

  testWidgets('an app that rebuilds before a failed write shows it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(_RebuildingCopyApp(write: () => write.future));
    await tester.tap(copyChipFinder);
    await tester.pump();
    await tester.pump();
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, _couldntCopy);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('an app that rebuilds before a successful write shows it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(_RebuildingCopyApp(write: () => write.future));
    await tester.tap(copyChipFinder);
    await tester.pump();
    await tester.pump();
    write.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('an app rebuilding every 100ms shows its outcome', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    await tester.pumpWidget(_TickingCopyApp(write: () => write.future));
    await tester.tap(copyChipFinder);
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    write.completeError(StateError('clipboard refused'));
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, _couldntCopy);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    handle.dispose();
  });

  testWidgets('a rebuild with the same onCopy keeps the pending write', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final write = Completer<void>();
    var copies = 0;
    Future<void> copy() {
      copies++;
      return write.future;
    }

    Widget build() => _chipApp(CloudyCopyChip(value: _host, onCopy: copy));
    await tester.pumpWidget(build());
    await tester.tap(copyChipFinder);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(build());
    write.complete();
    // The settle runs in a microtask; its frame lands on the next pump.
    await tester.pump();
    await tester.pump();
    expect(copies, 1);
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    await tester.pump(const Duration(seconds: 2));
    handle.dispose();
  });

  testWidgets('the failed glyph fades and pops in and out', (tester) async {
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(
          value: _host,
          onCopy: () => throw StateError('clipboard refused'),
        ),
      ),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    // Into the beat: neither whole nor opaque on its first frame.
    expect(copyChipOpacity(tester, CloudyIcons.error), lessThan(1));
    expect(copyChipScale(tester, CloudyIcons.error), closeTo(0.6, 0.01));
    var elapsed = CloudyMotion.near ~/ 2;
    await tester.pump(elapsed);
    final mid = copyChipOpacity(tester, CloudyIcons.error);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));
    final midScale = copyChipScale(tester, CloudyIcons.error);
    expect(midScale, greaterThan(0.6));
    expect(midScale, lessThan(1));
    await tester.pump(const Duration(milliseconds: 400));
    elapsed += const Duration(milliseconds: 400);
    expect(copyChipOpacity(tester, CloudyIcons.error), 1);
    expect(copyChipScale(tester, CloudyIcons.error), closeTo(1, 0.001));
    // Out of the beat: the copy glyph fades in rather than cutting.
    await tester.pump(
      const Duration(milliseconds: 1200) -
          elapsed -
          const Duration(milliseconds: 1),
    );
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipOpacity(tester, CloudyIcons.copy), greaterThan(0));
    expect(copyChipOpacity(tester, CloudyIcons.copy), lessThan(1));
    await tester.pumpAndSettle();
    expect(copyChipOpacity(tester, CloudyIcons.copy), 1);
  });

  testWidgets('reduce motion snaps the failed glyph and keeps the beat', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(
          value: _host,
          onCopy: () => throw StateError('clipboard refused'),
        ),
      ),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    // No fade or pop: the glyph stands whole on its first frame.
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    expect(copyChipOpacity(tester, CloudyIcons.error), 1);
    expect(copyChipScale(tester, CloudyIcons.error), 1);
    expect(tester.getSemantics(copyChipFinder).label, _couldntCopy);
    // The hold is the same 1200ms, and the copy glyph returns whole.
    await tester.pump(const Duration(milliseconds: 1199));
    expect(copyChipIcon(CloudyIcons.error), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipOpacity(tester, CloudyIcons.copy), 1);
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    handle.dispose();
  });

  test('a failed write is logged through dart:developer in both paths', () {
    String code(String path) =>
        File(path)
            .readAsStringSync()
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty && !line.startsWith('//'))
            .join(' ');
    // The UI shows only "Couldn't copy": the error and its stack go to the
    // developer log from the shared beat's one failure path, which both the
    // throw and the failed future reach, under the chip's own name.
    final beat = code('lib/src/copy_beat.dart');
    const log =
        "developer.log( 'onCopy failed', name: logName, error: error, "
        'stackTrace: stack, );';
    for (final line in [
      'on Object catch (error, stack) { _fail(error, stack); return; }',
      'onError: _fail)',
      '(Object error, StackTrace stack) { $log _settle(failed: true); }',
    ]) {
      expect(line.allMatches(beat), hasLength(1), reason: line);
    }
    expect('developer.log('.allMatches(beat), hasLength(1));
    final chip = code('lib/src/copy_chip.dart');
    expect(chip, contains("logName: 'cloudy_xui.CloudyCopyChip'"));
    for (final source in [beat, chip]) {
      expect(source, isNot(contains('FlutterError.reportError')));
      expect(source, isNot(contains('print(')));
    }
  });

  testWidgets('danger on well clears 3:1 in both themes', (tester) async {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      await tester.pumpWidget(
        _chipApp(
          CloudyCopyChip(
            value: _host,
            onCopy: () => throw StateError('clipboard refused'),
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(copyChipFinder);
      await tester.pump();
      await tester.pump(CloudyMotion.near + CloudyMotion.tint);
      final colour = IconTheme.of(
        tester.element(copyChipIcon(CloudyIcons.error)),
      ).color!;
      final box = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('cloudyCopyChipBox')),
      );
      final well = (box.decoration as BoxDecoration).color!;
      expect(
        contrastRatio(colour, well),
        greaterThanOrEqualTo(3),
        reason: '${brightness.name}: $colour on $well',
      );
      await tester.pump(const Duration(seconds: 2));
    }
  });
}

/// An app whose `onCopy`, a new closure on every build, marks a rebuild before
/// its write settles, as a screen that sets state from its own copy handler
/// does.
class _RebuildingCopyApp extends StatefulWidget {
  /// Constructs the app around [write].
  // ignore: unnecessary_type_name_in_constructor
  const _RebuildingCopyApp({required this.write});

  final Future<void> Function() write;

  @override
  State<_RebuildingCopyApp> createState() => _RebuildingCopyAppState();
}

class _RebuildingCopyAppState extends State<_RebuildingCopyApp> {
  int _rebuilds = 0;

  @override
  Widget build(BuildContext context) {
    Future<void> copy() {
      setState(() => _rebuilds++);
      return widget.write();
    }

    return _chipApp(CloudyCopyChip(value: _host, onCopy: copy));
  }
}

/// An app that rebuilds every 100ms, its `onCopy` an inline closure rebuilt
/// with it.
class _TickingCopyApp extends StatefulWidget {
  /// Constructs the app around [write].
  // ignore: unnecessary_type_name_in_constructor
  const _TickingCopyApp({required this.write});

  final Future<void> Function() write;

  @override
  State<_TickingCopyApp> createState() => _TickingCopyAppState();
}

class _TickingCopyAppState extends State<_TickingCopyApp> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => widget.write()));
}
