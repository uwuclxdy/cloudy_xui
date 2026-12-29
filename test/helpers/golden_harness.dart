// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The golden harness every component family reuses: one widget wrapped in the
// cloudy theme for both brightnesses, at the two text scales, painted on its
// own page and card grounds (a translucent fill must composite over the theme
// it renders, never alchemist's default blue). Families append their own
// variant/state scenarios; this owns the theme + scale + ground corners.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart'
    show CloudyGroundKind, CloudyOpaqueGround, buildCloudyTheme;
import 'package:material_ui/material_ui.dart';

/// The two text scales every golden family exercises.
const List<(String, TextScaler)> cloudyGoldenScales = [
  ('1.0x', TextScaler.noScaling),
  ('1.3x', TextScaler.linear(1.3)),
];

/// One golden scenario: [name] label, the cloudy theme for [brightness], at
/// [textScaler], on the page and card grounds. [platform] pins a fine or
/// coarse platform for the control ladder. [disableAnimations] rests busy cues
/// so an infinite spinner still settles (the web's reduced-motion
/// replacement).
Widget cloudyScenario({
  required String name,
  required Brightness brightness,
  required TextScaler textScaler,
  required Widget Function() childBuilder,
  TargetPlatform? platform,
  bool disableAnimations = false,
  bool singleGround = false,
}) {
  return GoldenTestScenario(
    name: name,
    child: _CloudyGrounds(
      brightness: brightness,
      textScaler: textScaler,
      disableAnimations: disableAnimations,
      platform: platform,
      singleGround: singleGround,
      childBuilder: childBuilder,
    ),
  );
}

/// The four corners (both brightnesses, both scales) for one widget state.
List<Widget> cloudyCorners({
  required String namePrefix,
  required Widget Function() childBuilder,
  TargetPlatform? platform,
  bool disableAnimations = false,
}) {
  return [
    for (final brightness in Brightness.values)
      for (final (label, scaler) in cloudyGoldenScales)
        cloudyScenario(
          name: '$namePrefix ${brightness.name} $label',
          brightness: brightness,
          textScaler: scaler,
          disableAnimations: disableAnimations,
          platform: platform,
          childBuilder: childBuilder,
        ),
  ];
}

class _CloudyGrounds extends StatelessWidget {
  /// Constructs the theme, the media and the grounds round one sample.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudyGrounds({
    required this.brightness,
    required this.textScaler,
    required this.disableAnimations,
    required this.childBuilder,
    required this.singleGround,
    this.platform,
  });

  final Brightness brightness;
  final TextScaler textScaler;
  final bool disableAnimations;
  final Widget Function() childBuilder;
  final bool singleGround;
  final TargetPlatform? platform;

  @override
  Widget build(BuildContext context) {
    final theme = buildCloudyTheme(brightness: brightness);
    final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
    final data = platform == null ? theme : theme.copyWith(platform: platform);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: textScaler,
        disableAnimations:
            disableAnimations || MediaQuery.disableAnimationsOf(context),
      ),
      child: Localizations(
        locale: const Locale('en'),
        delegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Theme(
            data: data,
            child: singleGround
                ? _ground('page', p.bg, p.text3)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ground('page', p.bg, p.text3),
                      _ground('card', p.surface1, p.text3),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // The caption over a ground has a size of its own, so that a change of the
  // package's type moves only the goldens that draw it.
  static const TextStyle _caption = TextStyle(
    fontFamily: CloudyType.sansFamily,
    fontSize: 12,
    height: 1.2,
    fontWeight: CloudyType.w500,
  );

  Widget _ground(String label, Color color, Color text) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: CloudySpace.joined),
          child: Text(label, style: _caption.copyWith(color: text)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: CloudyRadii.allBlock,
          ),
          child: Padding(
            padding: const EdgeInsets.all(CloudySpace.inset),
            // The card ground is a card's, as `CloudyCard`'s own ground says.
            child: label == 'card'
                ? CloudyOpaqueGround(
                    kind: CloudyGroundKind.card,
                    child: childBuilder(),
                  )
                : childBuilder(),
          ),
        ),
      ],
    );
  }
}
