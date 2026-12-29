// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The sky family: a 390x844 phone page over the sky at rest and scrolled
// 400px (the sky 100px up, the cards 400px up), both brightnesses, both text
// scales, on the page ground (the sky is the page's ground, so there is no card
// corner).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

// The page's room, and the room between two cards, in px.
const double _pagePad = 16;
const double _cardGap = 16;

/// A page that owns its scroll controller, opened at [offset].
class _SkyPage extends StatefulWidget {
  /// Constructs the page at [offset].
  // ignore: unnecessary_type_name_in_constructor
  const _SkyPage({required this.offset});

  final double offset;

  @override
  State<_SkyPage> createState() => _SkyPageState();
}

class _SkyPageState extends State<_SkyPage> {
  late final ScrollController _controller = ScrollController(
    initialScrollOffset: widget.offset,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return SizedBox(
      width: 390,
      height: 844,
      child: ColoredBox(
        color: p.bg,
        child: CloudySky(
          controller: _controller,
          child: ListView(
            controller: _controller,
            padding: const EdgeInsets.all(_pagePad),
            children: [
              const SizedBox(height: CloudySpace.open),
              Text(
                'Deployments',
                style: CloudyType.scaled(
                  CloudyType.title.copyWith(color: p.text),
                  MediaQuery.textScalerOf(context),
                ),
              ),
              const SizedBox(height: CloudySpace.open),
              for (var i = 0; i < 24; i++) ...[
                CloudyCard(
                  child: Text(
                    'api-gateway, build ${41 - i}',
                    style: CloudyType.reading.copyWith(color: p.text2),
                  ),
                ),
                const SizedBox(height: _cardGap),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  goldenTest(
    'sky at rest and scrolled 400px',
    fileName: 'sky',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final offset in [0.0, 400.0])
          for (final brightness in Brightness.values)
            for (final (label, scaler) in cloudyGoldenScales)
              cloudyScenario(
                name: 'offset ${offset.toInt()} ${brightness.name} $label',
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.iOS,
                singleGround: true,
                childBuilder: () => _SkyPage(offset: offset),
              ),
      ],
    ),
  );
}
