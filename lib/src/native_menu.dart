// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Apple's side of CloudyMenu. On iOS 26+ (Liquid Glass, Reduce Transparency or
// not) the menu is Apple's own UIMenu (`ios/.../NativeMenu.swift`), and no panel
// of ours shows there. Each open sends the rows as data with the anchor's
// painted rect (`presentMenu` on the plugin's channel); Apple groups the rows
// between dividers, draws the destructive and disabled ones, and the reply is
// the pick as `{index, version}`, or null as it starts to close with no pick
// (its close animation still running natively). Rows the app changes while it
// is up go to it as the next version (`updateMenu`); a pick runs only from the
// version last sent, while the app's row still reads as the one sent, and a
// pick from earlier rows closes it quietly. The app closing it sends
// `dismissMenu`; the app opening it again (or keeping it open) inside its own
// `onOpenChanged(false)` presents it again, once. A present UIKit declines
// replies `declined`: the app hears a close with no pick and nothing is
// reported or presented again. A pick returns focus to the anchor; a close with
// no pick leaves it where it is. A menu with no row never presents. The rows
// keep Apple's font: UIKit takes none for a menu row.
//
// A checkbox row goes with its `checked` state, and Apple draws its checkmark
// and keeps the menu up when it is touched. Native flips and redraws the row
// inside the touch's own action, so the check never waits on Dart, then reports
// `menuToggled {id, index, version, checked}` on the plugin's channel; the
// present's reply stays open until the menu closes. A toggle runs only for the
// present that is up, from the version last sent, on a checkbox row that still
// reads as the one sent, flipping the state Dart sent; the flipped rows are
// then what native shows, so the app's rebuild taking the toggle sends nothing.
// Every other toggle of the present that is up runs nothing and sends the app's
// rows again under the next version, since native already drew it; so does an
// app's rebuild still showing a row's old state. An app that ignores a toggle
// without rebuilding leaves native's check showing until the menu closes.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The menu whose rows Apple's shows. Internal.
abstract interface class CloudyAppleMenuHost {
  /// Where the menu lives: the anchor's box is its own.
  BuildContext get context;

  /// Whether it is in the tree.
  bool get mounted;

  /// The rows the app has now.
  List<CloudyMenuEntry> get entries;

  /// Asks the app to close the menu.
  void askClose();

  /// Closes the menu and runs [item].
  void pick(CloudyMenuItem item);
}

/// The Apple's menu of one [CloudyAppleMenuHost]. Internal.
///
/// Each open counts one present, numbered across every menu so native closes
/// and updates only the one it names, and a reply landing after the app closed
/// it, or after a newer open, runs nothing.
class CloudyAppleMenu {
  /// Apple's menu for the host given here.
  CloudyAppleMenu(this._host);

  final CloudyAppleMenuHost _host;

  static const MethodChannel _channel = MethodChannel('cloudy_xui');
  static int _presents = 0;

  // The open being presented, null while none is.
  int? _live;
  // The rows native was sent for it, once it has them.
  _SentRows? _sent;
  // Native shows one present at a time, so its toggle reports go to the menu
  // that sent the last one; the present id decides whether they run.
  static CloudyAppleMenu? _shown;
  // Set from native's clean close the app rebuilt in answer to, until the
  // end of that frame.
  bool _reopen = false;

  /// Whether Apple's menu closed in this very frame and the app, answering,
  /// kept its menu open: the open is the app's, so it presents again.
  bool get reopens => _reopen && _live == null;

  /// How many entries of earlier rows it keeps for reading a late pick.
  int get history => _sent?.earlier.length ?? 0;

  /// Presents it from the anchor's rect, the rows as data, and runs the row
  /// native replies with.
  Future<void> present() async {
    final present = _live = ++_presents;
    _sent = null;
    // A glyph that fails to render is reported there; its row shows none.
    for (
      var icons = _unrendered(_host.entries);
      icons.isNotEmpty;
      icons = _unrendered(_host.entries)
    ) {
      await cloudyBarGlyphs(icons);
      if (!_host.mounted || _live != present) return;
    }
    // The anchor has its rect once the frame is laid out: a menu mounted
    // open presents after its first frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!_host.mounted || _live != present) return;
    if (!_host.entries.any((entry) => entry is CloudyMenuItem)) {
      // Apple's menu with no row would show nothing to pick or to close.
      _live = null;
      cloudyRunAppCallback(
        "while closing a menu with no row for Apple's menu to show",
        _host.askClose,
      );
      return;
    }
    final rect = _anchor;
    final shown = _data(_host.entries);
    _sent = _SentRows(shown);
    _shown = this;
    cloudyMenuToggled = _routeToggle;
    Object? reply;
    var answered = true;
    try {
      reply = await _channel.invokeMethod<Object?>('presentMenu', {
        'id': present,
        'anchor': {
          'x': rect.left,
          'y': rect.top,
          'width': rect.width,
          'height': rect.height,
        },
        'items': shown,
        'dark': _dark,
      });
    } on Exception catch (error, stack) {
      answered = false;
      // A present UIKit declined showed no menu: the app hears a close with
      // no pick, as for any failed present, but nothing is reported.
      if (error is! PlatformException || error.code != 'declined') {
        cloudyReport(
          error,
          stack,
          "while presenting Apple's menu; the menu closes",
        );
      }
    }
    if (!_host.mounted || _live != present) return;
    _onReply(reply);
    if (answered && _host.mounted && _rebuiltInAnswer) _armReopen();
  }

  // The anchor's painted rect in the window.
  Rect get _anchor {
    final box = _host.context.findRenderObject()! as RenderBox;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  bool get _dark => Theme.of(_host.context).brightness == Brightness.dark;

  // Whether the app asked to rebuild while it heard the close: a widget
  // above the menu is dirty, as the app's own `setState` in
  // `onOpenChanged` leaves it. An app answering later (after an await)
  // leaves none.
  bool get _rebuiltInAnswer {
    var dirty = false;
    _host.context.visitAncestorElements((element) {
      dirty = element.dirty;
      return !dirty;
    });
    return dirty;
  }

  // Native's close of a menu that presented lets the app open it again in
  // answer: when the app rebuilt while it heard the close, its rebuild in
  // that frame keeping `open` true with no menu up presents again. The
  // chance ends with that frame, so a close the app ignores or answers
  // after an await, a menu with no row, a declined present and a failed one
  // never present again on a later rebuild.
  void _armReopen() {
    _reopen = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _reopen = false)
      ..scheduleFrame();
  }

  // Native's reply names a row of one version of the rows it was sent. The
  // row runs only from the version last sent, while the app's row still
  // reads as the one sent; a pick from rows that changed under the user's
  // finger closes quietly, native having been faithful. The app's callbacks
  // run off the reply, outside any gesture, so the menu reports their throws.
  void _onReply(Object? reply) {
    final sent = _sent!;
    _live = null;
    _sent = null;
    if (reply case {'index': final int index, 'version': final int version}
        when sent.pickable(index, version)) {
      final current = version == sent.version;
      if (current ? _liveRow(index, sent.rows[index]) : null case final item?) {
        cloudyRunAppCallback(
          "while running the row picked in Apple's menu",
          () => _host.pick(item),
        );
      } else {
        _closeUnpicked();
      }
      return;
    }
    if (reply != null) {
      cloudyReport(
        FormatException(
          'presentMenu replied ${cloudyRepr(reply)}, not {index, version} '
          'naming an enabled row that is no checkbox, of a version of the '
          'rows sent (0 to '
          '${sent.version})',
        ),
        StackTrace.current,
        "while reading the row picked in Apple's menu; no row runs and the "
        'menu closes',
      );
    }
    // A close with no pick (a press outside) leaves focus where it is, as a
    // press outside ours does.
    _closeUnpicked();
  }

  void _closeUnpicked() => cloudyRunAppCallback(
    "while closing the menu with no row of Apple's menu run",
    _host.askClose,
  );

  CloudyMenuItem? _liveRow(int index, Map<String, Object?> shown) {
    final items = _host.entries;
    if (index >= items.length) return null;
    final item = items[index];
    return item is CloudyMenuItem && _sameEntry(_entryData(item), shown)
        ? item
        : null;
  }

  static void _routeToggle(Object? arguments) => _shown?._onToggled(arguments);

  // Native's report of a checkbox row it flipped and drew. It runs the row
  // only for the present that is up, from the version last sent, on a
  // checkbox row that still reads as the one sent (its state aside: the
  // app's rebuild for an earlier toggle may still be due), flipping the state
  // Dart sent. A toggle from an earlier present names a menu that has gone;
  // every other one leaves native showing a flip the app never heard, so the
  // app's rows go again under the next version. The present's reply stays
  // open.
  void _onToggled(Object? raw) {
    if (raw case {
      'id': final int id,
      'index': final int index,
      'version': final int version,
      'checked': final bool checked,
    }) {
      final present = _live;
      final sent = _sent;
      if (id != present || sent == null) return;
      final row =
          version == sent.version && index >= 0 && index < sent.rows.length
          ? sent.rows[index]
          : null;
      final item = switch (row) {
        {'enabled': true, 'checked': final bool was} when was != checked =>
          _liveCheckRow(index, row),
        _ => null,
      };
      final run = item?.onToggled;
      if (run == null) {
        if (version > sent.version) {
          cloudyReport(
            FormatException(
              'menuToggled named version $version, past the last sent '
              '(${sent.version})',
            ),
            StackTrace.current,
            "while reading a row toggled in Apple's menu; no row runs and "
            "the app's rows go again",
          );
        }
        update(force: true);
        return;
      }
      // The flip is what native shows now: the app's next rebuild sends
      // nothing if it took the toggle, and corrects native if it still shows
      // the old state; an app taking it after an await never blinks it off.
      sent.toggled(index, checked: checked);
      cloudyRunAppCallback(
        "while running the row toggled in Apple's menu",
        () => run(checked),
      );
      return;
    }
    cloudyReport(
      FormatException(
        'menuToggled sent ${cloudyRepr(raw)}, not {id: int, index: int, '
        'version: int, checked: bool}',
      ),
      StackTrace.current,
      "while reading a row toggled in Apple's menu; no row runs",
    );
  }

  CloudyMenuItem? _liveCheckRow(int index, Map<String, Object?> shown) {
    final items = _host.entries;
    if (index >= items.length) return null;
    final item = items[index];
    if (item is! CloudyMenuItem || item.checked == null) return null;
    final live = {..._entryData(item)}..remove('checked');
    return _sameEntry(live, {...shown}..remove('checked')) ? item : null;
  }

  /// Sends it the app's rows when they changed while it is up, or whatever they
  /// are when [force]d.
  void update({bool force = false}) {
    final present = _live;
    final sent = _sent;
    if (present == null || sent == null) return;
    final shown = sent.rows;
    final icons = _unrendered(_host.entries);
    if (icons.isNotEmpty) {
      unawaited(
        cloudyBarGlyphs(icons).then((_) {
          if (_host.mounted && _live == present) update(force: force);
        }),
      );
      return;
    }
    final rows = _data(_host.entries);
    if (!force &&
        rows.length == shown.length &&
        rows.indexed.every((e) => _sameEntry(e.$2, shown[e.$1]))) {
      return;
    }
    if (!_host.entries.any((entry) => entry is CloudyMenuItem)) {
      // No row left to pick: Apple's menu closes, and so does the app's.
      dismiss();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_host.mounted) _host.askClose();
      });
      return;
    }
    sent.add(rows);
    final version = sent.version;
    unawaited(
      _channel
          .invokeMethod<void>('updateMenu', {
            'id': present,
            'version': version,
            'items': rows,
          })
          .then(
            (_) => sent.ack(version),
            onError: (Object error, StackTrace stack) {
              cloudyReport(
                error,
                stack,
                "while updating Apple's menu's rows; it keeps the rows it "
                'showed',
              );
              sent.withdraw(version);
            },
          ),
    );
  }

  /// Closes it, once native has it, for the app closing it; its reply then runs
  /// nothing.
  void dismiss() {
    final present = _live;
    final sent = _sent != null;
    _live = null;
    _sent = null;
    if (!sent) return;
    unawaited(
      _channel
          .invokeMethod<void>('dismissMenu', {'id': present})
          .catchError(
            (Object error, StackTrace stack) =>
                cloudyReport(error, stack, "while dismissing Apple's menu"),
          ),
    );
  }

  /// Its host is gone.
  void dispose() {
    dismiss();
    if (identical(_shown, this)) _shown = null;
  }

  static Set<CloudyIcons> _unrendered(List<CloudyMenuEntry> items) => {
    for (final entry in items)
      if (entry case CloudyMenuItem(:final icon?)
          when !cloudyBarGlyphSettled(icon))
        icon,
  };

  static List<Map<String, Object?>> _data(List<CloudyMenuEntry> items) => [
    for (final entry in items) _entryData(entry),
  ];

  // Two rows as native shows them: a glyph compares by its bytes.
  static bool _sameEntry(Map<String, Object?> a, Map<String, Object?> b) =>
      a.length == b.length &&
      a.entries.every(
        (e) => switch ((e.value, b[e.key])) {
          (final Uint8List x, final Uint8List y) => listEquals(x, y),
          (final x, final y) => x == y && b.containsKey(e.key),
        },
      );

  static Map<String, Object?> _entryData(CloudyMenuEntry entry) =>
      switch (entry) {
        final CloudyMenuItem item => {
          'label': item.label,
          'destructive': item.danger,
          'enabled': item.acts,
          'icon': switch (item.icon) {
            final icon? => cloudyBarGlyph(icon),
            null => null,
          },
          'checked': ?item.checked,
        },
        CloudyMenuDivider() => const {'divider': true},
      };
}

/// The rows an open Apple's menu was sent: the last ones whole, under their
/// version (0 at the present, one more per update), and for every version
/// before only what a late pick from it is read against, its pickable rows
/// (enabled, and no checkbox row, which never closes the menu), one entry
/// per run of versions that share them, so a label ticking while the menu is
/// up keeps one entry. The last rows native acknowledged stay whole too: an
/// update that fails takes back every version after them, so the rows
/// Apple's menu still shows are the last again, and a pick naming a version
/// taken back reads as one never sent. A toggle native drew flips the last
/// rows in place, under their version.
final class _SentRows {
  /// Starts at version 0 with the rows the present sent.
  _SentRows(this.rows) : _acked = (rows: rows, version: 0);

  List<Map<String, Object?>> rows;
  int version = 0;
  final List<({int from, Set<int> pickable})> earlier = [];
  // Versions are never reused, a withdrawn one included.
  int _numbered = 0;
  ({List<Map<String, Object?>> rows, int version}) _acked;
  // The rows of each update native has not answered yet.
  final Map<int, List<Map<String, Object?>>> _pending = {};
  final Set<int> _withdrawn = {};

  /// Makes [next] the last rows sent, under the next version.
  void add(List<Map<String, Object?>> next) {
    final pickable = _pickableOf(rows);
    // A run of versions sharing the same pickable rows keeps one entry.
    if (!setEquals(earlier.lastOrNull?.pickable, pickable)) {
      earlier.add((from: version, pickable: pickable));
    }
    rows = next;
    version = ++_numbered;
    _pending[version] = next;
  }

  /// Native showed [shown], an update's version.
  void ack(int shown) {
    final acked = _pending.remove(shown);
    if (acked != null && shown > _acked.version) {
      _acked = (rows: acked, version: shown);
    }
  }

  /// Takes back [failed], an update native never showed. Once no later
  /// update is in flight, the rows native last acknowledged are the last
  /// again and every version after them is taken back.
  void withdraw(int failed) {
    _pending.remove(failed);
    _withdrawn.add(failed);
    if (failed != version) return;
    rows = _acked.rows;
    version = _acked.version;
    _withdrawn.addAll(_pending.keys);
    _pending.clear();
    earlier.removeWhere((run) => run.from >= version);
  }

  /// Native flipped checkbox row [index] of the last rows to [checked] and
  /// drew it: those rows are what it shows now, so the version it named is
  /// one it has.
  void toggled(int index, {required bool checked}) {
    rows = [
      for (final (i, row) in rows.indexed)
        if (i == index) {...row, 'checked': checked} else row,
    ];
    _pending.remove(version);
    _acked = (rows: rows, version: version);
  }

  /// Whether [index] names a pickable row of [version], one these rows had.
  bool pickable(int index, int version) {
    if (version == this.version) {
      return index >= 0 && index < rows.length && _picks(rows[index]);
    }
    if (version < 0 || version > this.version) return false;
    if (_withdrawn.contains(version)) return false;
    return earlier
        .lastWhere((run) => run.from <= version)
        .pickable
        .contains(index);
  }

  static bool _picks(Map<String, Object?> row) =>
      row['enabled'] == true && !row.containsKey('checked');

  static Set<int> _pickableOf(List<Map<String, Object?>> rows) => {
    for (final (i, row) in rows.indexed)
      if (_picks(row)) i,
  };
}
