// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The typing box side by side: closed with a draft, a pile of files and a mode
// that warns; open with everything in it; while somebody speaks; locked. Then
// every state of a file and of a download.
//
// ignore_for_file: discarded_futures, unnecessary_type_name_in_constructor
// goldenTest registers tests; awaiting each would deadlock the runner. The
// constructor keeps the spelling the rest of the package has.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> {
  final List<CloudyComposerController> _boxes = [
    CloudyComposerController(text: 'Take the newest one'),
    CloudyComposerController(text: 'Take the newest one, and log it')..expand(),
    CloudyComposerController(text: 'So'),
    CloudyComposerController(),
  ];

  @override
  void dispose() {
    for (final box in _boxes) {
      box.dispose();
    }
    super.dispose();
  }

  static Widget _file(int i, CloudyAttachmentState state) =>
      CloudyAttachmentTile(
        key: ValueKey(i),
        name: 'screen-recording-$i.mp4',
        note: '48 MB',
        picture: i.isEven ? const ColoredBox(color: Color(0xFF7799AA)) : null,
        state: state,
        share: 0.5,
        onRemove: () {},
        onRetry: () {},
      );

  @override
  Widget build(BuildContext context) {
    final tools = [
      CloudyComposerTool(
        label: 'Opus',
        mark: const CloudyIcon(CloudyIcons.chart),
        atRest: true,
        onPressed: () {},
      ),
      CloudyComposerTool(
        label: 'Allow all',
        mark: const CloudyIcon(CloudyIcons.warning),
        bare: true,
        atRest: true,
        tone: CloudyTone.needsYou,
        onPressed: () {},
      ),
    ];
    final plus = CloudyButton(
      icon: CloudyIcons.plus,
      variant: CloudyButtonVariant.secondary,
      semanticLabel: 'Attach',
      onPressed: () {},
    );
    return SizedBox(
      width: 377,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CloudySpace.between,
        children: [
          CloudyComposer(
            controller: _boxes[0],
            leading: plus,
            tools: tools,
            attachments: [
              for (var i = 0; i < 3; i++) _file(i, CloudyAttachmentState.ready),
            ],
            onSend: () {},
          ),
          CloudyComposer(
            controller: _boxes[1],
            leading: plus,
            tools: tools,
            line: const CloudyComposerLine(
              'No permission to use the microphone.',
              action: 'Allow',
            ),
            attachments: [_file(0, CloudyAttachmentState.ready)],
            share: 0.4,
            onStop: () {},
            onSend: () {},
          ),
          CloudyComposer(
            controller: _boxes[2],
            dictation: CloudyDictation(
              state: CloudyDictationState.starting,
              level: const AlwaysStoppedAnimation(0),
              heard: 'the shop has two pages',
              onKeep: () {},
              onDrop: () {},
              onSend: () {},
            ),
            onSend: () {},
          ),
          CloudyComposer(
            controller: _boxes[3],
            locked: 'This phone can only read.',
            onSend: null,
          ),
          CloudyBlock(
            children: [
              CloudyBlockRow(
                child: Wrap(
                  spacing: CloudySpace.between,
                  runSpacing: CloudySpace.between,
                  children: [
                    for (final (i, state) in [
                      CloudyAttachmentState.arriving,
                      CloudyAttachmentState.loading,
                      CloudyAttachmentState.failed,
                      CloudyAttachmentState.failed,
                      CloudyAttachmentState.refused,
                      CloudyAttachmentState.refused,
                    ].indexed)
                      _file(i, state),
                  ],
                ),
              ),
              for (final state in CloudyDownloadState.values)
                CloudyDownloadRow(
                  name: 'Accurate',
                  size: '317 MB',
                  note: 'Fewer wrong words',
                  reason: 'The download stopped.',
                  state: state,
                  share: 0.4,
                  onLoad: () {},
                  onPause: () {},
                  onDelete: () {},
                ),
            ],
          ),
        ],
      ),
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (label, scaler) in cloudyGoldenScales) {
      goldenTest(
        'typing ${brightness.name} $label',
        fileName: 'typing_${brightness.name}_$label',
        builder: () => cloudyScenario(
          name: 'typing',
          brightness: brightness,
          textScaler: scaler,
          singleGround: true,
          childBuilder: _Typing.new,
        ),
      );
    }
  }
}
