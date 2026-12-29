// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable's failure always announces once, as its own alert: a
// CloudyCallout failure speaks its own title and body, whatever
// `failureLabel` says, and reads once; any other failure speaks
// `failureLabel`, its own text still read after it on a walk, and one without
// the label reports an error naming it. Live regions inside the failure (a
// page-notice callout, a labelled spinner shown with it) stand down under the
// table's alert; a spinner that arrives or relabels later posts its own.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/callout.dart' show CloudyAnnouncementOwner;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsNode, SemanticsRole;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/table_announce.dart';

const _columns = [
  CloudyTableColumn(label: 'Service'),
  CloudyTableColumn(label: 'Region'),
];

const String _title = 'Load failed';
const String _body = "Couldn't load services";

Widget _app({Widget? failure, String? failureLabel}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 760,
      child: SingleChildScrollView(
        child: CloudyDataTable(
          columns: _columns,
          rows: const [
            CloudyTableRow(key: 'a', cells: [Text('alpha'), Text('us')]),
          ],
          failure: failure,
          failureLabel: failureLabel,
        ),
      ),
    ),
  ),
);

/// Every node whose own label (as a platform reads it) contains [text].
List<SemanticsNode> _nodesReading(WidgetTester tester, String text) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    if (n.getSemanticsData().label.contains(text)) out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(tableRoot(tester));
  return out;
}

/// Shows [failure] after a loaded table and returns what was heard.
Future<Announcements> _arrive(
  WidgetTester tester,
  Widget failure, {
  String? failureLabel,
}) async {
  await tester.pumpWidget(_app());
  final heard = Announcements(tester);
  await heard.show(_app(failure: failure, failureLabel: failureLabel));
  return heard;
}

void _expectExactly(Announcements heard, String text) {
  expect(heard.ios, [text]);
  expect(heard.android, [text]);
}

void main() {
  for (final (name, failure) in <(String, Widget)>[
    (
      'a tappable CloudyCard',
      CloudyCard(onTap: () {}, child: const Text(_body)),
    ),
    (
      'a Semantics container',
      Semantics(container: true, child: const Text(_body)),
    ),
  ]) {
    testWidgets('$name failure announces its failureLabel once', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(tester, failure, failureLabel: _body);
      _expectExactly(heard, _body);
      expect(liveRegions(tester), hasLength(1));
      expect(
        liveRegions(tester).single.parent?.getSemanticsData().role,
        SemanticsRole.alert,
      );
      handle.dispose();
    });
  }

  testWidgets('a callout failure speaks its title and body, once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: _title,
        body: _body,
      ),
    );
    _expectExactly(heard, '$_title\n$_body');
    handle.dispose();
  });

  testWidgets("a callout failure's text is read from the widget, and a reader "
      'meets it once', (tester) async {
    final handle = tester.ensureSemantics();
    await _arrive(
      tester,
      const CloudyCallout(variant: CloudyCalloutVariant.danger, body: _body),
    );
    // The alert's own node speaks it; the callout's text node carries none,
    // so walking the table reads it once.
    final reading = _nodesReading(tester, _body);
    expect(reading, hasLength(1));
    expect(reading.single.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('a page-notice failure wrapped in another widget announces '
      'its failureLabel once', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const Padding(
        padding: EdgeInsets.all(8),
        child: CloudyCallout(
          variant: CloudyCalloutVariant.danger,
          body: _body,
          pageNotice: true,
        ),
      ),
      failureLabel: _body,
    );
    _expectExactly(heard, _body);
    expect(liveRegions(tester), hasLength(1));
    handle.dispose();
  });

  testWidgets("a labelled spinner in the failure's callout stays silent", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        body: _body,
        icon: CloudySpinner(semanticLabel: 'Retrying'),
      ),
    );
    _expectExactly(heard, _body);
    expect(liveRegions(tester), hasLength(1));
    // Still readable where it stands.
    expect(_nodesReading(tester, 'Retrying'), isNotEmpty);
    handle.dispose();
  });

  testWidgets('a non-callout failure with no failureLabel reports an error '
      'naming failureLabel, once', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(failure: const Text(_body)));
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect('$error', contains('failureLabel'));
    await tester.pumpWidget(_app(failure: const Text(_body)));
    expect(tester.takeException(), isNull);
    // A label clears it, and a later unlabelled one reports again.
    await tester.pumpWidget(
      _app(failure: const Text(_body), failureLabel: _body),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(_app(failure: const Text(_body)));
    expect('${tester.takeException()}', contains('failureLabel'));
    handle.dispose();
  });

  testWidgets('a cleared failure resets the report: the next unlabelled one '
      'reports again', (tester) async {
    await tester.pumpWidget(_app(failure: const Text(_body)));
    expect('${tester.takeException()}', contains('failureLabel'));
    await tester.pumpWidget(_app());
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(_app(failure: const Text(_body)));
    expect('${tester.takeException()}', contains('failureLabel'));
  });

  testWidgets('the error names the param, the type and the one rule', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        failure: CloudyCard(onTap: () {}, child: const Text(_body)),
      ),
    );
    final error = '${tester.takeException()}';
    expect(
      error,
      contains('CloudyDataTable: this failure has no failureLabel.'),
    );
    expect(
      error,
      contains(
        "The table reads its failure alert's text only from a CloudyCallout "
        'failure; this failure is a CloudyCard.',
      ),
    );
    expect(
      error,
      contains(
        'Pass failureLabel, the text the failure alert speaks, or pass the '
        'failure as a CloudyCallout.',
      ),
    );
  });

  testWidgets('a callout with an empty body speaks its title alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: _title,
        body: '',
      ),
    );
    _expectExactly(heard, _title);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  for (final (name, callout) in <(String, CloudyCallout)>[
    ('an empty body', const CloudyCallout(body: '')),
    ('an empty title and body', const CloudyCallout(title: '', body: '')),
  ]) {
    testWidgets('a callout with $name speaks failureLabel', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(
        tester,
        callout,
        failureLabel: 'Services did not load',
      );
      _expectExactly(heard, 'Services did not load');
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('a callout with $name and no failureLabel reports the '
        'error', (tester) async {
      await tester.pumpWidget(_app(failure: callout));
      final error = '${tester.takeException()}';
      expect(
        error,
        contains('CloudyDataTable: this failure has no failureLabel.'),
      );
      expect(
        error,
        contains(
          "The table reads its failure alert's text only from a "
          "CloudyCallout failure's title and body; this CloudyCallout has "
          'neither.',
        ),
      );
      expect(
        error,
        contains(
          'Pass failureLabel, the text the failure alert speaks, or give '
          'the callout a title or a body.',
        ),
      );
    });
  }

  testWidgets('a callout with an empty title speaks its body alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: '',
        body: _body,
      ),
    );
    _expectExactly(heard, _body);
    handle.dispose();
  });

  testWidgets('a callout failure speaks its own title and body whatever '
      'failureLabel says, and reads once', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: _title,
        body: _body,
      ),
      failureLabel: 'Services did not load',
    );
    _expectExactly(heard, '$_title\n$_body');
    expect(_nodesReading(tester, 'Services did not load'), isEmpty);
    final reading = _nodesReading(tester, _body);
    expect(reading, hasLength(1));
    expect(reading.single.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('a labelled non-callout failure reads its label, then its own '
      'text on a walk', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const Text(_body),
      failureLabel: 'Services did not load',
    );
    _expectExactly(heard, 'Services did not load');
    final walk = [
      for (final n in tester.semantics.simulatedAccessibilityTraversal())
        n.getSemanticsData().label,
    ];
    final label = walk.indexOf('Services did not load');
    expect(label, isNonNegative, reason: '$walk');
    expect(walk.indexOf(_body), greaterThan(label), reason: '$walk');
    handle.dispose();
  });

  testWidgets("a failureLabel flip keeps the failure's own state", (
    tester,
  ) async {
    var inits = 0;
    Widget app(String? label) => _app(
      failure: _Counted(onInit: () => inits++),
      failureLabel: label,
    );
    await tester.pumpWidget(app(_body));
    expect(inits, 1);
    await tester.pumpWidget(app(null));
    // The unlabelled stretch reports the missing label.
    expect('${tester.takeException()}', contains('failureLabel'));
    expect(inits, 1);
    await tester.pumpWidget(app(_body));
    expect(inits, 1);
  });

  testWidgets('the owner tells a standing callout when it stops speaking it', (
    tester,
  ) async {
    // The owner's own contract, below the table: the same callout instance
    // stays put while the owner's `speaks` changes, so only the owner's
    // notification can bring the callout's text back.
    final handle = tester.ensureSemantics();
    const callout = CloudyCallout(body: _body);
    Widget owned({required bool speaks}) => MaterialApp(
      theme: buildCloudyTheme(),
      home: CloudyAnnouncementOwner(
        speaks: speaks ? callout : null,
        child: callout,
      ),
    );
    await tester.pumpWidget(owned(speaks: true));
    expect(find.bySemanticsLabel(_body), findsNothing);
    await tester.pumpWidget(owned(speaks: false));
    expect(find.bySemanticsLabel(_body), findsOneWidget);
    handle.dispose();
  });

  for (final (name, failure) in <(String, Widget)>[
    ('a non-callout', const Text(_body)),
    ('a text-less callout', const CloudyCallout(body: '')),
  ]) {
    testWidgets('$name failure with an empty failureLabel reports the error', (
      tester,
    ) async {
      await tester.pumpWidget(_app(failure: failure, failureLabel: ''));
      expect(
        '${tester.takeException()}',
        contains('CloudyDataTable: this failure has no failureLabel.'),
      );
    });
  }

  testWidgets('a callout with text ignores an empty failureLabel', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(variant: CloudyCalloutVariant.danger, body: _body),
      failureLabel: '',
    );
    _expectExactly(heard, _body);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a callout failure with no failureLabel reports nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        failure: const CloudyCallout(
          variant: CloudyCalloutVariant.danger,
          body: _body,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a chart in a failure posts nothing of its own', (tester) async {
    // iOS speaks a live region that is new to the tree whatever its label,
    // so a chart's resting readout would post beside the table's alert.
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_body),
          SizedBox(
            width: 600,
            height: 200,
            child: CloudyChart(
              semanticLabel: 'Requests served',
              xLabels: chartDays,
              yAxis: chartAxis,
              series: chartLines,
            ),
          ),
        ],
      ),
      failureLabel: 'Services did not load',
    );
    _expectExactly(heard, 'Services did not load');
    expect(liveRegions(tester), hasLength(1));
    handle.dispose();
  });

  testWidgets('a callout whose body is blank speaks its title alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: _title,
        body: '  ',
      ),
    );
    _expectExactly(heard, _title);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a callout speaks its title and body trimmed', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        title: '  $_title ',
        body: '\n$_body  ',
      ),
    );
    _expectExactly(heard, '$_title\n$_body');
    handle.dispose();
  });

  for (final (name, callout) in <(String, CloudyCallout)>[
    ('a blank body', const CloudyCallout(body: '  ')),
    ('a blank title and body', const CloudyCallout(title: ' ', body: '\n\t')),
  ]) {
    testWidgets('a callout with $name speaks failureLabel', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(
        tester,
        callout,
        failureLabel: 'Services did not load',
      );
      _expectExactly(heard, 'Services did not load');
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('a callout with $name and no failureLabel reports the '
        'error', (tester) async {
      await tester.pumpWidget(_app(failure: callout));
      expect(
        '${tester.takeException()}',
        contains(
          "CloudyCallout failure's title and body; this CloudyCallout has "
          'neither.',
        ),
      );
    });
  }

  for (final (name, failure) in <(String, Widget)>[
    ('a non-callout', const Text(_body)),
    ('a text-less callout', const CloudyCallout(body: '')),
  ]) {
    testWidgets('$name failure with a blank failureLabel reports the error', (
      tester,
    ) async {
      await tester.pumpWidget(_app(failure: failure, failureLabel: ' \n'));
      expect(
        '${tester.takeException()}',
        contains('CloudyDataTable: this failure has no failureLabel.'),
      );
    });
  }

  testWidgets('a padded failureLabel speaks trimmed', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = await _arrive(
      tester,
      const Text(_body),
      failureLabel: '  Services did not load ',
    );
    _expectExactly(heard, 'Services did not load');
    handle.dispose();
  });

  group("a spinner in the failure: one post with the failure's alert, its "
      'own posts after', () {
    CloudyCallout failing(String body, {String? spinner}) => CloudyCallout(
      variant: CloudyCalloutVariant.danger,
      body: body,
      icon: spinner == null ? null : CloudySpinner(semanticLabel: spinner),
    );

    void expectHeard(Announcements heard, List<String> labels) {
      expect(heard.ios, labels);
      expect(heard.android, labels);
    }

    testWidgets('swapped in after the failure arrived, it posts its label '
        'once', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(tester, failing(_body));
      await heard.show(_app(failure: failing(_body, spinner: 'Retrying')));
      expectHeard(heard, [_body, 'Retrying']);
      handle.dispose();
    });

    testWidgets('relabelled after the failure arrived, it posts the new '
        'label once', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(tester, failing(_body, spinner: 'Retrying'));
      await heard.show(
        _app(failure: failing(_body, spinner: 'Retrying, attempt 2')),
      );
      expectHeard(heard, [_body, 'Retrying, attempt 2']);
      handle.dispose();
    });

    testWidgets('a new failure after a cleared one posts once again', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(tester, failing(_body, spinner: 'Retrying'));
      await heard.show(_app());
      await heard.show(_app(failure: failing(_body, spinner: 'Retrying')));
      expectHeard(heard, [_body, _body]);
      handle.dispose();
    });

    testWidgets('a new failure replacing a standing one, its spinner '
        'relabelled with it, posts the new alert, then the spinner its own '
        'label', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = await _arrive(tester, failing(_body, spinner: 'Retrying'));
      await heard.show(
        _app(failure: failing('Still down', spinner: 'Retrying, attempt 2')),
      );
      expectHeard(heard, [_body, 'Still down', 'Retrying, attempt 2']);
      handle.dispose();
    });
  });
}

/// A failure that counts its own `initState`s: one per mount.
class _Counted extends StatefulWidget {
  // A named type reads as the rest of the package's widgets do.
  // ignore: unnecessary_type_name_in_constructor
  const _Counted({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const Text(_body);
}
