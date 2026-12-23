// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The log view, the reference sheet's specimens: short output that hugs its
// lines, a long log capped at 30rem with the bottom edge fading at rest, the
// same log with `.no-scroll-fade`, and a line too long for the box wrapping
// inside it, both brightnesses, both text scales, on the page and card
// grounds. A second file holds the reference sheet's headed logs: the code
// head on a capped log, faded and with `.no-scroll-fade`.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'log view',
    fileName: 'log_view',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, view) in _views)
          ...cloudyCorners(
            namePrefix: name,
            childBuilder: () => SizedBox(width: 280, child: view),
          ),
      ],
    ),
  );

  goldenTest(
    'log view headed',
    fileName: 'log_view_headed',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, view) in _headed)
          ...cloudyCorners(
            namePrefix: name,
            childBuilder: () => SizedBox(width: 280, child: view),
          ),
      ],
    ),
  );
}

const _short =
    '13:58:01 drain requested\n'
    '13:58:02 connections handed to edge-1\n'
    '13:58:03 drain complete';

final String _long = [
  for (var i = 0; i < 30; i++)
    '14:02:${i.toString().padLeft(2, '0')} health check green on $i of 30',
].join('\n');

final _views = <(String, CloudyLogView)>[
  ('short', const CloudyLogView(text: _short)),
  ('capped', CloudyLogView(text: _long)),
  ('no fade', CloudyLogView(text: _long, scrollFade: false)),
  (
    'wrapped',
    const CloudyLogView(
      text:
          '14:02:11 build 4812 rolled out to 12 of 12 nodes, '
          'sha256:9f2c4e1b7a0d3c5e8f6a2b4d1c3e5f7a9b0c2d4e6f8a1b3c5d7e9f0a2b4c',
    ),
  ),
];

final _headed = <(String, CloudyLogView)>[
  (
    'headed',
    CloudyLogView(
      head: const CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
      text: _long,
    ),
  ),
  (
    'headed no fade',
    CloudyLogView(
      head: const CloudyCodeHead(fileName: 'edge-2.log', language: 'tail'),
      text: _long,
      scrollFade: false,
    ),
  ),
];
