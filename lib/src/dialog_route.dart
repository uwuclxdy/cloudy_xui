// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The route a dialog and an alert stand on, and their card. The part that was
// pressed turns into the question: its words become the title, which rides on
// the card's upper edge, and what the dialog holds comes to light under it line
// by line, where it stands for good. With no part to come out of it rises to
// the foot of the screen. On iOS 26+ it is one static glass pane in Apple's
// alert corner, which cannot be cut or faded: there it always rises. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/grown.dart';
import 'package:cloudy_xui/src/opening.dart'
    show CloudyOpener, CloudyPanelRoute;
import 'package:cloudy_xui/src/overlay_route.dart';
import 'package:cloudy_xui/src/pushed.dart'
    show CloudyHangs, CloudyHung, CloudyPush;
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Apple's alert corner on iOS 26+, its own setting read in-app on the iOS
/// 27 simulator: `UIAlertController`'s background view's 34pt corner radius.
const double _iosAlertRadius = 34;

/// A menu a dialog was asked from, or the dialog before it: where its card
/// stood on the screen, and what it was opened from.
typedef _Menu = ({
  CloudyHung? card,
  Iterable<CloudyOpener> Function() controls,
});

/// The dialog's route.
class CloudyModalRoute<T> extends PopupRoute<T>
    with CloudyOverlayRouteMixin<T> {
  /// Constructs the route.
  CloudyModalRoute({
    required this.builder,
    required this.opener,
    required this.barrierDismissible,
    required this.barrierLabel,
    super.settings,
    this.from,
    CloudyOpener? pressed,
    this.after,
    this.backValue,
  }) : asked = after == null && (from == null || pressed?.id == from)
           ? pressed
           : null,
       _dimmed = after?.dim ?? 0,
       _menu = _menuOf(pressed, after),
       _over = after == null ? _overOf(pressed) : after._over;

  /// The dialog's content.
  final WidgetBuilder builder;

  @override
  final BuildContext opener;

  @override
  final Object? from;

  @override
  final CloudyOpener? asked;

  // Where the part that was pressed is a row of a menu: the whole menu turns
  // into the dialog, and by the time that closes only what opened the menu is
  // there to go back to.
  final _Menu? _menu;

  static _Menu? _menuOf(CloudyOpener? row, CloudyModalRoute<Object?>? after) {
    if (after != null) {
      return (card: after.card, controls: () => after._ways);
    }
    if (row == null || !row.mounted) return null;
    final panel = cloudyPanelOf(row);
    if (panel != null) {
      return (
        card: panel.card,
        controls: () => [
          if (panel.control case final control?
              when CloudyOpener.stands(control))
            control,
        ],
      );
    }
    return switch (ModalRoute.of(row.context)) {
      CloudyPanelRoute(:final from?, :final card) => (
        card: card,
        controls: () => CloudyOpener.byId(from),
      ),
      _ => null,
    };
  }

  // What it was asked over, a sheet or another dialog.
  final CloudyOverlayRouteMixin<Object?>? _over;

  static CloudyOverlayRouteMixin<Object?>? _overOf(CloudyOpener? pressed) =>
      switch (pressed) {
        CloudyOpener(mounted: true, :final context) => switch (ModalRoute.of(
          context,
        )) {
          final CloudyOverlayRouteMixin<Object?> over => over,
          _ => null,
        },
        _ => null,
      };

  // Closing along with what it was asked over, it goes where that goes.
  @override
  Iterable<CloudyOpener> get openers => [
    ...from == null ? _menu?.controls() ?? const [] : super.openers,
    if (_over case final over? when over.leaving) ..._waysOf(over),
  ];

  static Iterable<CloudyOpener> _waysOf(
    CloudyOverlayRouteMixin<Object?> route,
  ) => [
    if (route.asked case final asked? when CloudyOpener.stands(asked)) asked,
    ...route.openers,
  ];

  Iterable<CloudyOpener> get _ways => _waysOf(this);

  /// The dialog whose place this one takes: that one was answered, and the
  /// next question follows.
  final CloudyModalRoute<Object?>? after;

  static final List<CloudyModalRoute<Object?>> _live = [];

  /// The dialog that has just been answered on [navigator], for one that is
  /// asked with nothing on the page pressed for it; null when there is none.
  static CloudyModalRoute<Object?>? answeredOn(
    NavigatorState navigator, {
    required CloudyOpener? pressed,
  }) => _live.reversed
      .where(
        (old) =>
            identical(old.navigator, navigator) &&
            old.leaving &&
            // One that fades or lies on glass cannot turn into another.
            !old.fades &&
            !CloudyGlassSupport.instance.value &&
            old.share > 0.5 &&
            (pressed == null || identical(_overOf(pressed), old)),
      )
      .firstOrNull;

  /// Its card on the screen, for what comes out of it.
  CloudyHung? get card {
    final box = _render;
    return box == null || !box.hasSize ? null : box.left;
  }

  _RenderDialog? _render;

  // How dark the page was already.
  final double _dimmed;
  double _dimAtPop = 1;

  @override
  double get dim => leaving
      ? _dimAtPop * (_leftFrom <= 0 ? 0 : (share / _leftFrom).clamp(0.0, 1.0))
      : _waits
      ? 0
      : _dimmed + (1 - _dimmed) * super.dim;

  // In its first picture it has not set out: that is still the last question's.
  bool get _waits => after != null && !leaving && animation!.value == 0;

  @override
  void install() {
    super.install();
    _live.add(this);
    if (after != null) animation!.addListener(_takePlace);
    animation!.addStatusListener((status) {
      if (status.isCompleted) _arrived = true;
    });
  }

  // Whether it has stood open: from then on it goes back to its part alone.
  bool _arrived = false;

  void _takePlace() {
    if (_waits) return;
    animation!.removeListener(_takePlace);
    if (after case final after? when after.navigator != null) {
      after.controller!.value = 0;
    }
  }

  // A button of something that closes along with it is no place to go back to.
  @override
  bool finds(CloudyOpener part) =>
      !leaving || part.routes.every((route) => route.isActive);

  /// What a back closes a non-dismissible route with: the route never pops
  /// itself on a back, which pops it with this value instead, so a pop from
  /// outside alone reads null. Null keeps the back's veto.
  final ({T value})? backValue;

  /// Whether an answer is at work: nothing closes the route until it is
  /// through.
  bool holds = false;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  SpringDescription get spring => CloudyMotion.travel;

  // Under the finger the answers can still be read.
  @override
  double get backReach => 0.4;

  // Where the pop found it.
  double _leftFrom = 1;

  // The part has its words again a little ahead of the spring, whose last bit
  // of way is long. Counted from where it was let go, so nothing leaps there.
  @override
  double get share {
    final at = super.share;
    if (fades || !leaving) return at;
    final gone = ((_leftFrom - at) / _early).clamp(0.0, 1.0);
    return math.max(0, cloudyAheadOf(at, controller!.velocity * gone));
  }

  static const double _early = 0.15;

  @override
  bool didPop(T? result) {
    _dimAtPop = dim;
    _leftFrom = animation!.value;
    return super.didPop(result);
  }

  // The same one opened again, never the next one.
  @override
  bool goesOnFrom(CloudyOverlayRouteMixin<Object?> old) =>
      after == null &&
      (super.goesOnFrom(old) ||
          from == null &&
              asked != null &&
              identical(old.asked, asked) &&
              old.runtimeType == runtimeType);

  // It goes on from what is on the screen, which is ahead of the old clock.
  double? _shown;

  @override
  void takeOver(CloudyOverlayRouteMixin<Object?> old) => _shown = old.share;

  @override
  AnimationController createAnimationController() {
    final clock = super.createAnimationController();
    if (_shown case final shown?) clock.value = shown.clamp(0.0, 1.0);
    return clock;
  }

  @override
  void onPopInvokedWithResult(bool didPop, T? result) {
    super.onPopInvokedWithResult(didPop, result);
    if (didPop) return;
    if (backValue case (:final value)? when !holds) {
      navigator?.pop(value);
    } else {
      refuse();
    }
  }

  // A back closes a route with a [backValue] too, by answering it.
  @override
  bool get backCloses =>
      !holds &&
      (backValue == null ? super.backCloses : !willHandlePopInternally);

  @override
  void closeByBack() => navigator!.pop(backValue?.value);

  final _Refusals _refusals = _Refusals();

  /// Shows that it stays: somebody tried to leave it.
  void refuse() => _refusals.add();

  @override
  void dispose() {
    _live.remove(this);
    _refusals.dispose();
    super.dispose();
  }

  @override
  Widget buildCard(BuildContext context) => _Dialog(route: this);
}

class _Refusals extends ChangeNotifier {
  void add() => notifyListeners();
}

/// The dialog's card, announced as a dialog. Off Apple's platforms it names
/// its route with the SDK's dialog label; on iOS and macOS it leaves the name
/// to the head, as Material's `AlertDialog` does.
class _Dialog extends StatefulWidget {
  const _Dialog({required this.route});

  final CloudyModalRoute<Object?> route;

  @override
  State<_Dialog> createState() => _DialogState();
}

class _DialogState extends State<_Dialog> with SingleTickerProviderStateMixin {
  late final Widget _built = CloudyFreshGuard(
    route: widget.route,
    child: RepaintBoundary(
      child: CloudyGround(
        tone: CloudyTone.plain,
        child: Builder(builder: widget.route.builder),
      ),
    ),
  );

  // How far it has sunk under a try to leave it that does not count.
  late final CloudyGlide _sunk = CloudyGlide(
    vsync: this,
    spring: CloudyMotion.fingerUp,
  );

  // A push that sinks it about once.
  static const double _push = 50;

  @override
  void initState() {
    super.initState();
    CloudyGlassSupport.instance.addListener(_onGlass);
    widget.route._refusals.addListener(_onRefused);
  }

  @override
  void dispose() {
    widget.route._refusals.removeListener(_onRefused);
    CloudyGlassSupport.instance.removeListener(_onGlass);
    _sunk.dispose();
    super.dispose();
  }

  void _onGlass() => setState(() {});

  void _onRefused() => _sunk.go(context, 0, speed: _push);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // The shape is the native glass's, so it follows the OS glass runs on.
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final glass = CloudyGlassSupport.instance.value;
    return _DialogBox(
      route: widget.route,
      safe: MediaQuery.paddingOf(context),
      keyboard: MediaQuery.viewInsetsOf(context).bottom,
      direction: Directionality.of(context),
      palette: p,
      glass: glass,
      // Glass is a view of the system's: it stands.
      sunk: glass ? null : _sunk,
      child: Semantics(
        key: const ValueKey('cloudyModalPanel'),
        role: SemanticsRole.dialog,
        scopesRoute: true,
        namesRoute: !cloudyApple ? true : null,
        label: cloudyApple
            ? null
            : MaterialLocalizations.of(context).dialogLabel,
        explicitChildNodes: true,
        child: CloudyPanelSurface(
          shape: CloudyGlassShape.radius(
            ios ? _iosAlertRadius : CloudyRadii.block,
          ),
          tonalRadius: CloudyRadii.allBlock,
          child: Material(
            type: MaterialType.transparency,
            textStyle: CloudyType.reading.copyWith(color: p.text),
            child: _built,
          ),
        ),
      ),
    );
  }
}

/// The words of a dialog, which ride on the upper edge of its card while that
/// grows out of its part: the card draws them then. The title comes out of the
/// part's own words, and what stands under it goes along.
class CloudyDialogWords extends SingleChildRenderObjectWidget {
  /// Marks [child] as the title.
  const CloudyDialogWords.title({required super.child, super.key})
    : _title = true;

  /// Marks [child] as what stands under the title.
  const CloudyDialogWords.body({required super.child, super.key})
    : _title = false;

  final bool _title;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWords(title: _title);
}

class _RenderWords extends RenderProxyBox {
  _RenderWords({required this.title});

  final bool title;

  /// The things in it, read once for a way.
  CloudyWholes? wholes;

  @override
  void performLayout() {
    super.performLayout();
    wholes = null;
  }

  bool _away = false;
  // Only the card sets it.
  // ignore: avoid_setters_without_getters
  set away(bool value) {
    if (value == _away) return;
    _away = value;
    markNeedsPaint();
  }

  @override
  bool paintsChild(RenderBox child) => !_away;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_away) super.paint(context, offset);
  }

  /// Paints it at [offset], as much of it as there is room for down to [to].
  void paintOnCard(
    PaintingContext context,
    Offset offset, {
    required double to,
    required double opacity,
  }) => (wholes ??= CloudyWholes.of(child!)).paint(
    context,
    offset,
    this,
    super.paint,
    from: 0,
    to: math.min(to, size.height),
    opacity: opacity,
  );
}

/// The card at its place on the screen.
class _DialogBox extends SingleChildRenderObjectWidget {
  const _DialogBox({
    required this.route,
    required this.safe,
    required this.keyboard,
    required this.direction,
    required this.palette,
    required this.glass,
    required this.sunk,
    required super.child,
  });

  final CloudyModalRoute<Object?> route;
  final EdgeInsets safe;
  final double keyboard;
  final TextDirection direction;
  final CloudyPalette palette;
  final bool glass;
  final CloudyGlide? sunk;

  @override
  _RenderDialog createRenderObject(BuildContext context) =>
      _RenderDialog(route)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderDialog renderObject) =>
      renderObject.take(this);
}

/// The first words in a box: the first line they stand on, and where so many of
/// their first letters do, both seen from its corner.
typedef _Label = ({Rect line, String words, Rect Function(int length) letters});

class _RenderDialog extends RenderCloudyCard implements CloudyHangs {
  _RenderDialog(this._dialog) : super(_dialog);

  final CloudyModalRoute<Object?> _dialog;

  EdgeInsets _safe = EdgeInsets.zero;
  double _keyboard = 0;
  TextDirection _direction = TextDirection.ltr;
  CloudyGlide? _sunk;

  void take(_DialogBox box) {
    ground = box.palette.surface1;
    scrim = box.palette.backdrop;
    declared = box.palette.declared;
    grows = !box.glass;
    if (!identical(_sunk, box.sunk)) {
      if (attached) _sunk?.removeListener(markNeedsPaint);
      _sunk = box.sunk;
      if (attached) _sunk?.addListener(markNeedsPaint);
    }
    _keyboard = box.keyboard;
    // The keyboard covers the safe area under it.
    final safe = box.safe.copyWith(
      bottom: math.max(box.safe.bottom, box.keyboard),
    );
    if (safe == _safe && box.direction == _direction) return;
    _safe = safe;
    _direction = box.direction;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _dialog._render = this;
    _sunk?.addListener(markNeedsPaint);
    route.animation?.addListener(_carry);
    CloudyPush.moves.addListener(_pushed);
  }

  @override
  void detach() {
    CloudyPush.moves.removeListener(_pushed);
    route.animation?.removeListener(_carry);
    _sunk?.removeListener(markNeedsPaint);
    if (identical(_dialog._render, this)) _dialog._render = null;
    super.detach();
  }

  // The page its part lies in moves: the dialog goes along.
  void _pushed() {
    placeAnew();
    markNeedsPaint();
  }

  Rect get _room =>
      _safe.deflateRect(Offset.zero & size).deflate(CloudySpace.edge);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final room = _room;
    final width = math.min(
      math.max<double>(0, room.width),
      CloudyLayout.column - 2 * CloudySpace.edge,
    );
    child!.layout(
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: math.max(0, room.height),
      ),
      parentUsesSize: true,
    );
    _wholes = null;
    _carried = null;
    _asks = true;
    placeAnew();
  }

  // Where the part last stood, asked once a layout: one that the keyboard
  // covers for a while, or that has scrolled off, keeps the card where it is.
  CloudyHung? _stood;
  bool _asks = true;

  @override
  CloudyHung? get hung => _menu ?? _stood;

  @override
  double get lower => _placed(hung?.rest).top - end.top;

  /// See [CloudyModalRoute.card].
  CloudyHung get left => CloudyHung.card(cardNow, this);

  @override
  Rect standing(Rect? part) {
    if (_asks && part != null) _stood = CloudyHung(part, partBox, this);
    _asks = false;
    return _placed(hung?.now);
  }

  // Over its part, toward where there is room: a part in the lower half keeps
  // its bottom edge, one in the upper half its top.
  Rect _placed(Rect? at) {
    final room = _room;
    final card = child!.size;
    double keep(double at, double low, double high) =>
        at.clamp(low, math.max(low, high));
    // In the middle, as a page's column is, unless the part lies beside that.
    final middle = room.center.dx - card.width / 2;
    return Offset(
          keep(
            at == null ? middle : keep(middle, at.right - card.width, at.left),
            room.left,
            room.right - card.width,
          ),
          keep(
            at == null
                ? room.bottom
                // By where that rests, or it would turn over as it is pushed.
                : hung!.rest.center.dy > size.height / 2
                ? at.bottom - card.height
                : at.top,
            room.top,
            room.bottom - card.height,
          ),
        ) &
        card;
  }

  @override
  BorderRadius get corners => CloudyRadii.allBlock;

  // On its way out of the part.

  CloudyWholes? _wholes;

  // The title and what stands under it, looked up once per layout.
  List<_RenderWords>? _carried;

  List<_RenderWords> get _words {
    final known = _carried;
    if (known != null && known.every((words) => words.attached)) return known;
    final found = <_RenderWords>[];
    void look(RenderObject at) =>
        at is _RenderWords ? found.add(at) : at.visitChildren(look);
    look(child!);
    return _carried = found;
  }

  // The card draws them from its first picture on the way to its last.
  void _carry() {
    if (!attached || !hasSize) return;
    for (final words in _words) {
      words.away = growing;
    }
  }

  // Wide early, so that a line has its room before the next one comes, and high
  // early enough that the last answer is not waited for.
  @override
  Rect cardOnWay(Rect seen, double t) {
    final from = _from(seen);
    final left = 1 - t.clamp(0.0, 1.0);
    final wide = left * left;
    final high = left * math.sqrt(left);
    return Rect.fromLTRB(
      end.left + (from.left - end.left) * wide,
      end.top + (from.top - end.top) * high,
      end.right + (from.right - end.right) * wide,
      end.bottom + (from.bottom - end.bottom) * high,
    );
  }

  // The menu it was asked from, in this box.
  late final CloudyHung? _menu = _dialog._menu?.card?.within(this);

  // What it took the place of is enough to come out of. Under a keyboard a page
  // is lower, and its last rows are out of sight until that has gone: it sets
  // out toward where its part stood.
  @override
  Rect? get setsOut =>
      _setsOut || _dialog.leaving && _keyboard > 0 ? hung?.now : null;

  bool get _setsOut => _menu != null && !_dialog.leaving && !_dialog._arrived;

  // It comes out of the whole menu, and goes on to what opened that as it
  // closes, from half way too.
  Rect _from(Rect seen) {
    final menu = _menu?.now;
    if (menu == null || _dialog._arrived) return seen;
    if (!_dialog.leaving) return menu;
    final from = _dialog._leftFrom;
    final still = from <= 0 ? 0.0 : (_dialog.share / from).clamp(0.0, 1.0);
    return Rect.lerp(seen, menu, still)!;
  }

  // The next question comes out of the last one, not out of the page.
  @override
  bool get showsPart => _dialog.after == null || !_setsOut;

  @override
  Color fillAtFirst(Color own) => _setsOut ? ground : own;

  @override
  Offset contentOnWay(Rect card) => cloudyLying(end, card, _direction);

  // The part's words keep to the edge they begin at.
  @override
  Offset partOnWay(Rect card, Rect box, Rect seen) {
    final from = _from(seen);
    return Offset(
      _direction == TextDirection.ltr
          ? card.left + box.left - from.left
          : card.right + box.left - from.right,
      card.top + box.top - from.top,
    );
  }

  @override
  double get groundThere => 0.1;

  // The words of the dialog come as those of the part go, which the slow end of
  // the way back would show one over the other: there they are gone before. The
  // same words stand still, and those of the next question come at once.
  static const double _same = 0.18;
  static const double _coming = 0.13;

  double get _comes => _dialog.leaving || showsPart && _setsOut
      ? 0.15
      : showsPart
      ? 0.08
      : 0;

  static double _ramp(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  static _Label? _labelOf(RenderBox? box) {
    if (box == null || !box.hasSize) return null;
    _Label? found;
    void look(RenderObject at) {
      if (found != null) return;
      if (at is! RenderParagraph) return at.visitChildren(look);
      final words = at.text.toPlainText();
      final runs = at.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: words.length),
      );
      if (words.trim().isEmpty || runs.isEmpty) return;
      Rect round(Iterable<TextBox> runs) => MatrixUtils.transformRect(
        at.getTransformTo(box),
        runs
            .map((run) => run.toRect())
            .fold(runs.first.toRect(), (all, run) => all.expandToInclude(run)),
      );
      found = (
        // A line of words in two directions is in several runs.
        line: round(
          runs.where((run) => run.top < runs.first.toRect().center.dy),
        ),
        words: words,
        letters: (length) => round(
          at.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: length),
          ),
        ),
      );
    }

    box.visitChildren(look);
    return found;
  }

  @override
  void paintOnWay(
    PaintingContext context,
    Offset offset,
    Rect card,
    Color ground,
    double t,
  ) {
    final at = contentOnWay(card);
    final left = 1 - t.clamp(0.0, 1.0);
    final comes = _ramp(t, _comes, _comes + _coming);
    Offset ownOf(RenderBox words) =>
        MatrixUtils.transformPoint(words.getTransformTo(child), Offset.zero);
    final carried = _words.where((words) => words._away);
    final title = carried.where((words) => words.title).firstOrNull;
    final passing = <CloudyPassing>[];
    // How far over their last place on the card the words ride.
    var over = 0.0;
    VoidCallback? paintTitle;
    if (title != null) {
      final own = ownOf(title);
      final first = _labelOf(title);
      if ((partAt(card), _labelOf(part?.box)) case (final at?, final label?)) {
        _label = label;
        _labelAt = label.line.shift(at - card.topLeft);
      }
      // A row of a menu lies where the answers will: the title comes over it.
      final label = _setsOut ? null : _label;
      final ltr = _direction == TextDirection.ltr;
      final labelAt = _labelAt;
      final firstAt = first?.line.shift(own);
      // The part begins with the same words, on one line of the title and at
      // the same distance from the edge.
      final length = label?.words.trimRight().length ?? 0;
      final begins =
          label != null &&
              first != null &&
              first.words.startsWith(label.words.trimRight())
          ? first.letters(length)
          : null;
      final beginsAt = begins?.shift(own);
      final same =
          beginsAt != null &&
          beginsAt.height < 1.5 * firstAt!.height &&
          (ltr
                      ? labelAt.left - beginsAt.left
                      : card.width - labelAt.right - end.width + beginsAt.right)
                  .abs() <
              2;
      if (label != null && firstAt != null) {
        over = (labelAt.center.dy - firstAt.center.dy) * left;
      }
      final place = Offset(at.dx + own.dx, card.top + own.dy + over);
      final seen = same ? _ramp(t, 0, _same) : comes;
      passing.add((
        from: place.dy - at.dy,
        to: place.dy - at.dy + title.size.height - CloudySpace.joined,
        there: seen,
      ));
      // The same words are as large as the part's at first.
      final small = same ? label!.letters(length).width / begins!.width : 1.0;
      final scale = 1 - (1 - small.clamp(0.7, 1.4)) * left;
      final hold = first == null
          ? Offset.zero
          : ltr
          ? first.line.centerLeft
          : first.line.centerRight;
      void draw(PaintingContext context, Offset offset) => title.paintOnCard(
        context,
        offset + place,
        to: card.bottom - place.dy,
        opacity: seen,
      );
      paintTitle = () {
        if (scale == 1) {
          _scaled.layer = null;
          return draw(context, offset);
        }
        final fixed = place + hold;
        _scaled.layer = context.pushTransform(
          true,
          offset,
          Matrix4.translationValues(fixed.dx, fixed.dy, 0)
            ..scaleByDouble(scale, scale, 1, 1)
            ..translateByDouble(-fixed.dx, -fixed.dy, 0, 1),
          draw,
          oldLayer: _scaled.layer,
        );
      };
    }
    cloudyPaintUnfolded(
      context,
      offset,
      child!,
      at: at,
      card: card,
      ground: ground,
      opacity: comes,
      wholes: () => _wholes ??= CloudyWholes.of(child!),
      passing: passing,
      margin: CloudySpace.nested,
    );
    for (final words in carried) {
      if (words.title) continue;
      final own = ownOf(words);
      final place = Offset(at.dx + own.dx, card.top + own.dy + over);
      // They keep clear of what stands under them for good, into the space
      // between: their last line would be waited for.
      final foot = math.min(
        card.bottom,
        end.top + own.dy + words.size.height + CloudySpace.between,
      );
      words.paintOnCard(
        context,
        offset + place,
        to: foot - place.dy,
        opacity: comes,
      );
    }
    paintTitle?.call();
  }

  // The part's words as last seen, and where on the card: it can leave the page
  // on the way.
  _Label? _label;
  Rect _labelAt = Rect.zero;

  final LayerHandle<TransformLayer> _scaled = LayerHandle<TransformLayer>();

  // Where nothing travels the ground comes before the words, or they would be
  // read through those of the page. Glass only fades as a whole.
  @override
  bool paintStill(PaintingContext context, Offset offset, double t) {
    if (!grows) return false;
    _still.layer = cloudyFaded(
      context,
      offset,
      cloudyStillGround(t),
      _still.layer,
      (context, offset) {
        context.canvas.drawRRect(
          corners.toRRect(end).shift(offset),
          Paint()..color = ground,
        );
        _stillWords.layer = cloudyFaded(
          context,
          offset,
          cloudyStillWords(t),
          _stillWords.layer,
          (context, offset) => context.paintChild(child!, offset + end.topLeft),
        );
      },
    );
    return true;
  }

  final LayerHandle<OpacityLayer> _still = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _stillWords = LayerHandle<OpacityLayer>();

  // It gives way to a try to leave it, and stays.

  double get _give {
    final wide = child!.size.width;
    return wide == 0 ? 1 : 1 - 2 * _gives * (_sunk?.value ?? 0) / wide;
  }

  // Further than a pressed part draws in: nobody's finger is on it.
  static const double _gives = 6;

  final LayerHandle<TransformLayer> _given = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _given.layer = null;
    _scaled.layer = null;
    _still.layer = null;
    _stillWords.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_dialog._waits) return;
    final give = _give;
    if (give == 1) {
      _given.layer = null;
      return super.paint(context, offset);
    }
    final centre = end.center;
    _given.layer = context.pushTransform(
      true,
      offset,
      Matrix4.translationValues(centre.dx, centre.dy, 0)
        ..scaleByDouble(give, give, 1, 1)
        ..translateByDouble(-centre.dx, -centre.dy, 0, 1),
      super.paint,
      oldLayer: _given.layer,
    );
  }

  // A finger beside a dialog that may not be left.
  Offset? _down;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    if (!route.barrierDismissible && size.contains(position)) {
      result.add(BoxHitTestEntry(this, position));
    }
    return false;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent) _down = event.position;
    if (event is! PointerUpEvent) return;
    final down = _down;
    _down = null;
    if (down == null || (event.position - down).distance > kTouchSlop) return;
    if (route.isCurrent && !end.contains(entry.localPosition)) {
      _dialog.refuse();
    }
  }
}
