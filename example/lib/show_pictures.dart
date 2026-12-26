// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A walk by the sea in one page: its picture, what changed in the plan, where
// it starts and what somebody wrote beside it, with the sky behind all of it.
//
// PLACEHOLDER(copy): every word on this page.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

const String _place = '54.4316, 13.5668';

/// The page of one walk.
class ShowPictures extends StatefulWidget {
  /// Constructs the page.
  const ShowPictures({super.key});

  @override
  State<ShowPictures> createState() => _ShowPicturesState();
}

class _ShowPicturesState extends State<ShowPictures> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final reading = CloudyType.reading.copyWith(color: p.text2);
    return CloudyScreen(
      head: CloudyTopBar(title: 'Chalk cliffs', onBack: wayBack(context)),
      body: (context, padding) => CloudySky(
        controller: _scroll,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.between,
            children: [
              const CloudyZoomImage(
                child: CloudyImagePlaceholder(
                  label: 'the cliffs from the beach',
                  aspectRatio: 4 / 3,
                ),
              ),
              CloudyGroup(
                'The plan',
                children: [
                  CloudyBlockRow(
                    child: Wrap(
                      spacing: CloudySpace.point,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('We meet at', style: reading),
                        const CloudyDiffMark(
                          text: '9:00',
                          variant: CloudyDiffVariant.remove,
                        ),
                        const CloudyDiffMark(
                          text: '10:30',
                          variant: CloudyDiffVariant.add,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              CloudyInfoTable(
                rows: [
                  const CloudyInfoRow.text(key: 'Length', text: '8 km'),
                  CloudyInfoRow.child(
                    key: 'Start',
                    child: CloudyCopyChip(
                      value: _place,
                      onCopy: () =>
                          Clipboard.setData(const ClipboardData(text: _place)),
                    ),
                  ),
                ],
              ),
              const CloudyGroup(
                'Notes',
                children: [
                  CloudyBlockRow(child: CloudyAnnot(label: 'Mira')),
                  CloudyBlockRow(
                    child: CloudyAnnot(
                      variant: CloudyAnnotVariant.mark,
                      child: Text('The stairs are closed after rain'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
