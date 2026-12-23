// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The top bar's give-way probes: fixture bars, the controls a bar draws read
// back off the tree, each control's natural width measured on its own, and
// the give-way order: a labelled action shows only its icon, then trailing
// actions fold into one overflow menu, the last ones first, then the title
// cuts. Every width here is measured off a laid-out widget, never taken from
// the bar's own code.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'bar_samples.dart';

/// `.navbar-actions { gap: 8px }`: between two controls of one end.
const double fitGap = 8;

/// The room the bar keeps on each side of its title, and between its two
/// ends when it has no title.
const double fitMiddleSpacing = 12;

/// One control of a fixture bar.
typedef FitItem = ({String label, CloudyIcons? icon, bool enabled});

/// A fixture bar: what each slot holds.
class FitShape {
  /// Constructs a [FitShape].
  // ignore: unnecessary_type_name_in_constructor
  const FitShape(
    this.name, {
    this.drawer = false,
    this.back = false,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.cta,
  });

  /// The shape's name in a failure.
  final String name;

  /// Whether the page has a drawer, so the bar's start holds the menu.
  final bool drawer;

  /// Whether the bar takes an onBack (drawn on desktops only).
  final bool back;

  /// The title.
  final String? title;

  /// The subtitle.
  final String? subtitle;

  /// The trailing actions.
  final List<FitItem> actions;

  /// The CTA.
  final FitItem? cta;

  /// Whether the bar has a middle.
  bool get hasMiddle => title != null || subtitle != null;
}

/// An enabled icon action.
FitItem iconItem(String label, CloudyIcons icon) =>
    (label: label, icon: icon, enabled: true);

/// An enabled label-only action.
FitItem textItem(String label) => (label: label, icon: null, enabled: true);

/// The bar of [shape], each press recorded in [taps] by its label.
CloudyTopBar fitBar(FitShape shape, List<String> taps) {
  CloudyBarItem item(FitItem i) => CloudyBarItem(
    label: i.label,
    icon: i.icon,
    onPressed: i.enabled ? () => taps.add(i.label) : null,
  );
  final cta = shape.cta;
  return CloudyTopBar(
    title: shape.title,
    subtitle: shape.subtitle,
    onBack: shape.back ? () => taps.add('back') : null,
    actions: [for (final a in shape.actions) item(a)],
    cta: cta == null ? null : item(cta),
  );
}

/// [shape]'s bar on a page, with a drawer when the shape has one.
Widget fitPage(FitShape shape, List<String> taps) => CloudyScaffold(
  topBar: fitBar(shape, taps),
  drawer: shape.drawer ? const Drawer() : null,
  body: const SizedBox.expand(),
);

/// What a drawn control of the bar is.
enum FitKind {
  /// The drawer's menu.
  menu,

  /// `< Back`.
  back,

  /// One of the actions.
  action,

  /// The overflow menu's button.
  overflow,

  /// The CTA.
  cta,
}

/// One control the bar draws.
typedef DrawnItem = ({
  FitKind kind,
  String name,
  bool labelled,
  Rect box,
  Finder finder,
});

/// The bar's onstage buttons.
final Finder barButtons = find.descendant(
  of: find.byType(CloudyTopBar),
  matching: find.byType(CloudyButton),
);

/// The overflow menu's button.
final Finder overflowButton = find.descendant(
  of: find.byType(CloudyTopBar),
  matching: find.byWidgetPredicate(
    (w) => w is CloudyButton && w.icon == CloudyIcons.more,
  ),
);

/// The tip naming an icon-only control that keeps no label of its own, else
/// the empty string.
String _tooltipName(WidgetTester tester, Finder finder) {
  final tip = find.ancestor(of: finder, matching: find.byType(CloudyTooltip));
  if (tip.evaluate().isEmpty) return '';
  return tester.widget<CloudyTooltip>(tip).message;
}

/// Every control the bar draws, in visual order from the left.
List<DrawnItem> drawnItems(WidgetTester tester) {
  final out = <DrawnItem>[];
  for (var i = 0; i < barButtons.evaluate().length; i++) {
    final finder = barButtons.at(i);
    final button = tester.widget<CloudyButton>(finder);
    final name = (button.semanticLabel?.isNotEmpty ?? false)
        ? button.semanticLabel!
        : button.label ?? _tooltipName(tester, finder);
    final kind = switch (button.icon) {
      CloudyIcons.menu when button.label == null => FitKind.menu,
      CloudyIcons.chevronLeft => FitKind.back,
      CloudyIcons.more when button.label == null => FitKind.overflow,
      _ when button.variant == CloudyButtonVariant.fill => FitKind.cta,
      _ => FitKind.action,
    };
    final body = find.descendant(
      of: finder,
      matching: find.byKey(const ValueKey('cloudyButtonBody')),
    );
    out.add((
      kind: kind,
      name: name,
      labelled: button.label != null,
      box: tester.getRect(body),
      finder: finder,
    ));
  }
  out.sort((a, b) => a.box.left.compareTo(b.box.left));
  return out;
}

/// The natural widths of a shape's controls on one platform and text scale,
/// each laid out alone with no width limit.
typedef FitNaturals = ({
  double icon,
  double backLabelled,
  Map<String, double> labelled,
});

/// The width each of [shape]'s controls takes on its own: the icon-only
/// button, `< Back` with its label, and each label-only action and CTA.
/// Leaves the tree holding the measurement; the caller pumps its bar next.
Future<FitNaturals> measureNaturals(
  WidgetTester tester,
  FitShape shape, {
  required TargetPlatform platform,
  required TextScaler scaler,
}) async {
  final view = tester.view;
  final saved = (view.physicalSize, view.devicePixelRatio);
  view
    ..physicalSize = const Size(4000, 1200)
    ..devicePixelRatio = 1;
  Widget probe(String key, Widget child) => UnconstrainedBox(
    alignment: Alignment.centerLeft,
    child: KeyedSubtree(key: ValueKey(key), child: child),
  );
  final labelled = [
    for (final a in shape.actions)
      if (a.icon == null) (a, CloudyButtonVariant.primary),
    if (shape.cta case final cta? when cta.icon == null)
      (cta, CloudyButtonVariant.fill),
  ];
  // Under a Scaffold, as `fitPage` mounts the bar: Material's body text
  // style (its 0.25 tracking) reaches every label the same way.
  await tester.pumpWidget(
    barApp(
      Scaffold(
        body: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              probe(
                'icon',
                CloudyButton(
                  icon: CloudyIcons.more,
                  semanticLabel: 'icon',
                  onPressed: () {},
                ),
              ),
              probe(
                'back',
                CloudyButton(
                  icon: CloudyIcons.chevronLeft,
                  label: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () {},
                ),
              ),
              for (final (item, variant) in labelled)
                probe(
                  'label ${item.label}',
                  CloudyButton(
                    label: item.label,
                    variant: variant,
                    onPressed: () {},
                  ),
                ),
            ],
          ),
        ),
      ),
      platform: platform,
      scaler: scaler,
    ),
  );
  double width(String key) => tester.getSize(find.byKey(ValueKey(key))).width;
  final result = (
    icon: width('icon'),
    backLabelled: width('back'),
    labelled: {
      for (final (item, _) in labelled)
        item.label: width('label ${item.label}'),
    },
  );
  view
    ..physicalSize = saved.$1
    ..devicePixelRatio = saved.$2;
  return result;
}

/// One state of the give-way: whether `< Back` keeps its label, how many
/// actions stay on the bar (the first ones), and whether the CTA does.
typedef FitConfig = ({bool backLabelled, int shown, bool ctaShown});

/// Whether [shape]'s bar folds anything into its overflow menu in [c].
bool fitFolds(FitShape shape, FitConfig c) =>
    c.shown < shape.actions.length || (shape.cta != null && !c.ctaShown);

/// The give-way's states in order, from nothing given way to all of it: the
/// back's label, then each action from the last, then the CTA. A step that
/// frees no room is left out: the bar keeps its direct control.
List<FitConfig> giveWayOrder(
  FitShape shape, {
  required bool backDrawn,
  required FitNaturals naturals,
  required double middle,
}) {
  final n = shape.actions.length;
  final hasCta = shape.cta != null;
  final all = <FitConfig>[(backLabelled: backDrawn, shown: n, ctaShown: true)];
  if (backDrawn) all.add((backLabelled: false, shown: n, ctaShown: true));
  for (var k = n - 1; k >= 0; k--) {
    all.add((backLabelled: false, shown: k, ctaShown: true));
  }
  if (hasCta) all.add((backLabelled: false, shown: 0, ctaShown: false));
  final out = <FitConfig>[];
  var least = double.infinity;
  for (final c in all) {
    final need = fitNeed(
      shape,
      c,
      naturals,
      backDrawn: backDrawn,
      middle: middle,
    );
    if (out.isEmpty || need < least - 0.01) {
      out.add(c);
      least = need;
    }
  }
  return out;
}

double _row(List<double> widths) => widths.isEmpty
    ? 0
    : widths.reduce((a, b) => a + b) + fitGap * (widths.length - 1);

/// The width [c] takes with its title and subtitle whole ([middle] their
/// widest line), as the bar spaces it.
double fitNeed(
  FitShape shape,
  FitConfig c,
  FitNaturals n, {
  required bool backDrawn,
  required double middle,
}) {
  double width(FitItem item) =>
      item.icon == null ? n.labelled[item.label]! : n.icon;
  final lead = _row([
    if (shape.drawer) n.icon,
    if (backDrawn && c.backLabelled) n.backLabelled,
    if (backDrawn && !c.backLabelled) n.icon,
  ]);
  final trail = _row([
    for (final a in shape.actions.take(c.shown)) width(a),
    if (fitFolds(shape, c)) n.icon,
    if (shape.cta case final cta? when c.ctaShown) width(cta),
  ]);
  if (shape.hasMiddle) return lead + trail + middle + 2 * fitMiddleSpacing;
  return lead + trail + (lead > 0 && trail > 0 ? fitMiddleSpacing : 0);
}

/// The widest whole line of the bar's title and subtitle as drawn.
double drawnMiddle(WidgetTester tester, FitShape shape) {
  var widest = 0.0;
  for (final text in [?shape.title, ?shape.subtitle]) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    final width = paragraph.getMaxIntrinsicWidth(double.infinity);
    if (width > widest) widest = width;
  }
  return widest;
}

/// Whether the line drawing [text] is cut to `…`.
bool drawnCut(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines;

/// The middle line drawing now (its [which]: `title` or `subtitle`): while a
/// form change fades, the form it leaves paints beside it under another key.
Finder liveLine(String which) => find.descendant(
  of: find.byKey(ValueKey('$which line')),
  matching: find.byKey(const ValueKey('lineNow')),
);

/// The rect of the middle line [which] draws in now.
Rect liveLineRect(WidgetTester tester, String which) => tester.getRect(
  find.descendant(of: liveLine(which), matching: find.byType(RichText)),
);

/// Whether the middle line [which] draws cut now.
bool liveCut(WidgetTester tester, String which) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: liveLine(which), matching: find.byType(RichText)),
    )
    .didExceedMaxLines;

/// The room [item] is drawn in: `< Back`'s, the overflow button's, the CTA's,
/// or the cell of the action this bar draws, found from its own body (an
/// action's cell is keyed by the item, not by its place in the list); null
/// for the drawer's menu, which no room holds.
Finder? fitCell(FitShape shape, DrawnItem item) => switch (item.kind) {
  FitKind.menu => null,
  FitKind.back => find.byKey(const ValueKey('back')),
  FitKind.overflow => find.byKey(const ValueKey('more')),
  FitKind.cta => find.byKey(const ValueKey('cta')),
  FitKind.action => find.ancestor(
    of: item.finder,
    matching: find.byWidgetPredicate((w) {
      final key = w.key;
      return key is ValueKey<(String, Object)> && key.value.$1 == 'action';
    }),
  ),
};

/// Whether `< Back` draws on [platform].
bool drawsBackOn(TargetPlatform platform) =>
    platform == TargetPlatform.macOS ||
    platform == TargetPlatform.windows ||
    platform == TargetPlatform.linux;
