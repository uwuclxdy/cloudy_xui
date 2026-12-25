// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Numbers on a phone: what a plan has left, how a service runs, which jobs are
// on their way, and the table they are compared in. One small app, written the
// way an app that reads its numbers from a server is: every part waits, fails
// and goes stale with the reading it shows.
// PLACEHOLDER(copy): every word on both pages.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

/// How much of one limit is used, and where work moves on.
typedef Limit = ({String name, double used, String resets, double? movesOn});

/// One region of the service.
typedef Region = ({String id, String name, String place, List<double>? load});

/// One job that runs.
typedef Job = ({
  String id,
  String name,
  String now,
  int steps,
  int done,
  double memory,
  bool asks,
});

/// One service as the table lists it.
typedef Service = ({String name, String owner, String change, int p99});

/// One reading of everything the page shows.
@immutable
class Usage {
  /// Constructs a reading.
  const Usage({
    required this.limits,
    required this.requests,
    required this.failed,
    required this.hours,
    required this.day,
    required this.week,
    required this.regions,
    required this.jobs,
  });

  /// The plan's limits.
  final List<Limit> limits;

  /// Requests today.
  final int requests;

  /// The share of them that failed, in percent.
  final double failed;

  /// The hours of [day].
  final List<String> hours;

  /// Thousands of requests, every two hours up to now.
  final List<double> day;

  /// Thousands of requests, every day.
  final List<double> week;

  /// Where the service runs.
  final List<Region> regions;

  /// What runs now.
  final List<Job> jobs;
}

/// A server that takes a moment to answer, with numbers that move a little at
/// every reading.
class UsageServer {
  int _readings = 0;

  /// Reads once.
  Future<Usage> read() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final n = _readings++;
    double sway(double value, int i) =>
        value * (1 + 0.12 * math.sin(n * 2.1 + i));
    return Usage(
      limits: [
        (
          name: '5h',
          used: math.min(1, 0.62 + 0.09 * n),
          resets: 'Resets in 1 h 40 min',
          movesOn: 0.95,
        ),
        (name: '7d', used: 0.41, resets: 'Resets in 3 days', movesOn: null),
      ],
      requests: 1284 + 37 * n,
      failed: 0.4,
      // Every reading knows one more hour, and the oldest one goes.
      hours: [for (var i = n; i < n + 12; i++) '${(2 * i + 8) % 24}:00'],
      day: [
        for (var i = n; i < n + 12; i++)
          10 + 6 * math.sin(i / 1.9) + 2.4 * math.sin(i * 1.3),
      ],
      week: [
        for (final (i, v) in const [
          12.4,
          14.1,
          13.2,
          16.8,
          18.9,
          9.4,
          11.7,
        ].indexed)
          sway(v, i),
      ],
      regions: const [
        (id: 'eu', name: 'Frankfurt', place: '12 machines', load: [0.34, 0.58]),
        (id: 'us', name: 'Virginia', place: '9 machines', load: [0.97, 0.44]),
        (id: 'ap', name: 'Singapore', place: 'Sends no load', load: null),
      ],
      jobs: [
        const (
          id: 'move',
          name: 'Move images to the new bucket',
          now: 'Copying 1,204 of 3,310 files',
          steps: 6,
          done: 4,
          memory: 0.86,
          asks: true,
        ),
        (
          id: 'index',
          name: 'Rebuild the search index',
          now: 'Reading the orders',
          steps: 5,
          done: math.min(5, 1 + n),
          memory: 0.24,
          asks: false,
        ),
      ],
    );
  }

  /// The services, sorted by [sort].
  Future<List<Service>> services() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return const [
      (
        name: 'checkout',
        owner: 'Payments',
        change: 'Sends the receipt before the order is stored',
        p99: 182,
      ),
      (name: 'search', owner: 'Catalogue', change: 'New index', p99: 96),
      (
        name: 'accounts',
        owner: 'Identity',
        change: 'Signs people out after ninety days without a visit',
        p99: 61,
      ),
      (name: 'images', owner: 'Catalogue', change: 'None', p99: 340),
    ];
  }
}

CloudyPalette _palette(BuildContext context) =>
    CloudyTokens.of(context).palette;

/// What the plan has left, and how the service runs.
class UsagePage extends StatefulWidget {
  /// Constructs the page.
  const UsagePage({super.key});

  @override
  State<UsagePage> createState() => _UsagePageState();
}

class _UsagePageState extends State<UsagePage> {
  final UsageServer _server = UsageServer();
  Usage? _usage;
  bool _reads = false;
  bool _offline = false;
  int _span = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  // The first reading waits with placeholders; a later one keeps the numbers
  // on the page and lets them move to the new ones.
  Future<void> _read({bool anew = false}) async {
    if (_reads) return;
    setState(() {
      _reads = true;
      if (anew) _usage = null;
    });
    final usage = await _server.read();
    if (!mounted) return;
    setState(() {
      _reads = false;
      _offline = false;
      _usage = usage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final usage = _usage;
    return CloudyScreen(
      head: _Head(
        'Usage',
        first: !Navigator.canPop(context),
        actions: [
          _HeadButton(
            label: 'Read again',
            icon: CloudyIcons.refresh,
            onPressed: _reads ? null : _read,
          ),
        ],
      ),
      body: (context, padding) => ListView(
        padding: padding + const EdgeInsets.only(bottom: CloudySpace.speaker),
        children: [
          _PlanCard(usage: usage, stale: _offline),
          const SizedBox(height: CloudySpace.between),
          _Beside(
            gap: CloudySpace.between,
            children: [
              CloudyStatCard(
                label: 'Requests today',
                value: usage == null ? null : _grouped(usage.requests),
                delta: '12% more than last week',
              ),
              CloudyStatCard(
                label: 'Failed',
                value: usage == null ? null : '${usage.failed}%',
                delta: '0.2 less than last week',
                deltaTone: CloudyDeltaTone.up,
              ),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          _RequestsCard(
            usage: usage,
            span: _span,
            onSpan: (span) => setState(() => _span = span),
          ),
          const _Heading('Regions'),
          CloudyLoadingSwap(
            waiting: const _RowsWaiting(count: 3),
            semanticLabel: 'Loading the regions',
            child: usage == null
                ? null
                : CloudyBlock(
                    children: [
                      for (final region in usage.regions)
                        _RegionRow(
                          region,
                          stale: _offline,
                          key: ValueKey(region.id),
                        ),
                    ],
                  ),
          ),
          const _Heading('Jobs'),
          CloudyLoadingSwap(
            waiting: const _RowsWaiting(count: 2, story: true),
            semanticLabel: 'Loading the jobs',
            child: usage == null
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: CloudySpace.between,
                    children: [
                      for (final job in usage.jobs)
                        CloudyBlock(
                          key: ValueKey(job.id),
                          tone: job.asks ? CloudyTone.needsYou : null,
                          children: [_JobRow(job, stale: _offline)],
                        ),
                    ],
                  ),
          ),
          const _Heading('More'),
          CloudyBlock(
            children: [
              CloudyBlockRow.pressable(
                id: 'services',
                semanticLabel: 'Services',
                onPressed: () => Navigator.push(
                  context,
                  CloudyPageRoute<void>(
                    from: 'services',
                    builder: (_) => ServicesPage(server: _server),
                  ),
                ),
                child: const _RowLabel('Services', opens: true),
              ),
              CloudyBlockRow.pressable(
                semanticLabel: 'Offline',
                toggled: _offline,
                onPressed: () => setState(() => _offline = !_offline),
                child: _RowLabel(
                  'Offline',
                  value: _offline ? 'The numbers are old' : 'Off',
                ),
              ),
              CloudyBlockRow.pressable(
                semanticLabel: 'Load everything again',
                onPressed: () => _read(anew: true),
                child: const _RowLabel('Load everything again'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _grouped(int value) {
  final digits = '$value';
  final cut = digits.length - 3;
  return cut <= 0
      ? digits
      : '${digits.substring(0, cut)},${digits.substring(cut)}';
}

/// The plan and its limits: the one thing on the page that is large.
class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.usage, required this.stale});

  final Usage? usage;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final p = _palette(context);
    return CloudyBlock(
      children: [
        CloudyBlockRow(
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.edge,
            children: [
              Row(
                spacing: CloudySpace.inset,
                children: [
                  Expanded(
                    child: Text(
                      'Team plan',
                      style: CloudyType.title.copyWith(color: p.text),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      stale ? 'Read 27 min ago' : 'Read just now',
                      textAlign: TextAlign.end,
                      style: CloudyType.note.copyWith(color: p.text4),
                    ),
                  ),
                ],
              ),
              // The meters hold their own room while they wait.
              for (final (i, name) in const ['5h', '7d'].indexed)
                CloudyMeter.line(
                  label: name,
                  value: usage?.limits[i].used ?? 0,
                  valueText: _percent(usage?.limits[i].used ?? 0.5),
                  variant: switch (usage?.limits[i]) {
                    null => CloudyMeterVariant.loading,
                    (used: >= 1, name: _, resets: _, movesOn: _) =>
                      CloudyMeterVariant.over,
                    (:final used, :final movesOn?, name: _, resets: _)
                        when used >= movesOn =>
                      CloudyMeterVariant.warn,
                    _ => CloudyMeterVariant.normal,
                  },
                  limit: usage?.limits[i].movesOn,
                  hint: usage?.limits[i].resets ?? '',
                  stale: stale,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String _percent(double share) => '${(share * 100).round()}%';

/// The requests over a day or a week.
class _RequestsCard extends StatelessWidget {
  const _RequestsCard({
    required this.usage,
    required this.span,
    required this.onSpan,
  });

  final Usage? usage;
  final int span;
  final ValueChanged<int> onSpan;

  static const List<String> _days = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
  ];

  // What each region took to answer, in milliseconds. One of them sent nothing
  // for a day.
  static const List<(String, List<double?>)> _answers = [
    ('Frankfurt', [142, 150, 138, 171, 164, 129, 133]),
    ('Virginia', [208, 214, 260, 312, 284, 231, 240]),
    ('Singapore', [96, 91, 104, null, 118, 99, 87]),
  ];

  @override
  Widget build(BuildContext context) {
    final p = _palette(context);
    final day = span == 0;
    final labels = day ? usage?.hours ?? const <String>[] : _days;
    return CloudyBlock(
      children: [
        CloudyBlockRow(
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.inset,
            children: [
              Row(
                spacing: CloudySpace.inset,
                children: [
                  Expanded(
                    child: Text(
                      'Requests',
                      style: CloudyType.name.copyWith(color: p.text),
                    ),
                  ),
                  CloudySegmented(
                    segments: const ['Day', 'Week'],
                    selectedIndex: span,
                    onSelected: onSpan,
                  ),
                ],
              ),
              CloudyChart(
                semanticLabel: day
                    ? 'Requests, every two hours'
                    : 'Requests this week, by day',
                variant: day ? CloudyChartVariant.line : CloudyChartVariant.bar,
                xLabels: labels,
                yAxis: CloudyChartAxis(
                  min: 0,
                  max: 20,
                  format: (value) => '${value.round()}k',
                ),
                loading: usage == null ? 'Loading the requests' : null,
                series: [
                  if (usage case final usage?)
                    CloudyChartSeries(
                      name: day ? 'Today' : 'This week',
                      values: day ? usage.day : usage.week,
                      format: (value) => '${value.toStringAsFixed(1)}k',
                    ),
                ],
              ),
            ],
          ),
        ),
        CloudyBlockRow(
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.inset,
            children: [
              Text(
                'Time to answer',
                style: CloudyType.name.copyWith(color: p.text),
              ),
              CloudyChart(
                semanticLabel: 'Time to answer this week, by region',
                xLabels: _days,
                yAxis: CloudyChartAxis(
                  min: 0,
                  max: 400,
                  format: (value) => '${value.round()} ms',
                ),
                legend: CloudyChartLegend.toggle,
                loading: usage == null ? 'Loading the answers' : null,
                series: [
                  for (final (name, values) in _answers)
                    CloudyChartSeries(name: name, values: values),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Two things side by side, or under each other once the text is so large that
/// neither would have room to be read. The second is [end] wide at the plain
/// text size, or as wide as the first.
class _Beside extends StatelessWidget {
  const _Beside({required this.children, required this.gap, this.end});

  final List<Widget> children;
  final double gap;
  final double? end;

  @override
  Widget build(BuildContext context) {
    final size = CloudyType.note.fontSize!;
    final grown = MediaQuery.textScalerOf(context).scale(size) / size;
    final [first, second] = children;
    if (grown >= 1.5) {
      return Padding(
        // A line alone would stand on the row's edge.
        padding: EdgeInsets.only(bottom: end == null ? 0 : CloudySpace.nested),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: end == null ? gap : CloudySpace.nested,
          children: [first, second],
        ),
      );
    }
    return Row(
      crossAxisAlignment: end == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      spacing: gap,
      children: [
        Expanded(child: first),
        if (end case final end?)
          SizedBox(width: end * grown, child: second)
        else
          Expanded(child: second),
      ],
    );
  }
}

/// A region with its two loads, or the dots of one that sends none.
class _RegionRow extends StatelessWidget {
  const _RegionRow(this.region, {required this.stale, super.key});

  final Region region;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final load = region.load;
    return CloudyBlockRow(
      minHeight: CloudyControls.rowNamed,
      child: _Beside(
        gap: CloudySpace.inset,
        end: 120,
        children: [
          _Named(region.name, note: region.place),
          if (load == null)
            const CloudyMeter.bar(
              label: 'Load',
              value: 0,
              semanticValue: 'Not known',
              variant: CloudyMeterVariant.unknown,
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, name) in const ['CPU', 'RAM'].indexed)
                  CloudyMeter.small(
                    label: name,
                    labelWidth: 24,
                    value: load[i],
                    variant: load[i] > 0.95
                        ? CloudyMeterVariant.over
                        : CloudyMeterVariant.quiet,
                    stale: stale,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A job with the steps it has done and the memory it has used.
class _JobRow extends StatelessWidget {
  const _JobRow(this.job, {required this.stale});

  final Job job;
  final bool stale;

  @override
  Widget build(BuildContext context) => CloudyBlockRow(
    minHeight: CloudyControls.rowStory,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Named(job.name, note: job.now),
        const SizedBox(height: CloudySpace.nested),
        Row(
          children: [
            CloudyBeads(
              count: job.steps,
              done: job.done,
              semanticLabel: 'Steps',
              stale: stale,
            ),
            const Spacer(),
            CloudyRing(
              value: job.memory,
              size: CloudyRingSize.row,
              semanticLabel: 'Memory used',
              variant: job.memory >= 0.8
                  ? CloudyRingVariant.warn
                  : CloudyRingVariant.normal,
            ),
          ],
        ),
      ],
    ),
  );
}

/// The wait of a list: the same blocks and heights as its rows.
class _RowsWaiting extends StatelessWidget {
  const _RowsWaiting({required this.count, this.story = false});

  final int count;
  final bool story;

  @override
  Widget build(BuildContext context) {
    final row = CloudyBlockRow(
      minHeight: story ? CloudyControls.rowStory : CloudyControls.rowNamed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CloudySkeleton.line(style: CloudyType.name, width: story ? 220 : 120),
          CloudySkeleton.line(width: story ? 160 : 80),
        ],
      ),
    );
    if (!story) return CloudyBlock(children: List.filled(count, row));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.between,
      children: List.filled(count, CloudyBlock(children: [row])),
    );
  }
}

/// The services side by side.
class ServicesPage extends StatefulWidget {
  /// Constructs the page.
  const ServicesPage({required this.server, super.key});

  /// Where they are read.
  final UsageServer server;

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  List<Service>? _services;
  bool _failed = false;
  CloudyTableSort _sort = CloudyTableSort.none;
  Set<Object> _picked = {};

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read({bool fails = false}) async {
    setState(() {
      _services = null;
      _failed = false;
    });
    final services = await widget.server.services();
    if (!mounted) return;
    setState(() {
      _failed = fails;
      _services = services;
    });
  }

  List<Service> get _sorted {
    final list = [...?_services];
    final CloudyTableSort(:key, :direction) = _sort;
    if (direction == CloudySortDirection.none) return list;
    list.sort(
      (a, b) => key == 'p99' ? a.p99 - b.p99 : a.name.compareTo(b.name),
    );
    return direction == CloudySortDirection.descending
        ? list.reversed.toList()
        : list;
  }

  static const String _address = 'eu-1.acme.dev';

  CloudyInfoRow get _state {
    final (text, mark) = _services == null
        ? ('Asking', CloudyMarkState.working)
        : _failed
        ? ('No answer', CloudyMarkState.stopped)
        : ('Runs', CloudyMarkState.done);
    return CloudyInfoRow.text(
      key: 'State',
      text: text,
      mark: CloudyStateMark(mark),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _palette(context);
    return CloudyScreen(
      head: _Head(
        _picked.isEmpty ? 'Services' : '${_picked.length} picked',
        actions: [
          _HeadButton(
            label: 'Read again',
            icon: CloudyIcons.refresh,
            onPressed: _read,
          ),
        ],
      ),
      body: (context, padding) => ListView(
        padding: padding + const EdgeInsets.only(bottom: CloudySpace.speaker),
        children: [
          CloudyDataTable(
            columns: const [
              CloudyTableColumn(label: 'Service', sortKey: 'name'),
              CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
              CloudyTableColumn(label: 'Owner'),
              CloudyTableColumn(label: 'Last change'),
            ],
            rows: [
              for (final s in _sorted)
                CloudyTableRow(
                  key: s.name,
                  selectLabel: 'Pick ${s.name}',
                  cells: [
                    Text(s.name),
                    Text('${s.p99} ms'),
                    Text(s.owner),
                    Text(s.change),
                  ],
                ),
            ],
            sort: _sort,
            onSortChanged: (sort) => setState(() => _sort = sort),
            selected: _picked,
            onSelectionChanged: (picked) => setState(() => _picked = picked),
            loading: _services == null,
            loadingRows: 4,
            loadingLabel: 'Loading the services',
            failure: _failed
                ? CloudyCallout(
                    variant: CloudyCalloutVariant.danger,
                    title: 'The services could not be read',
                    body: 'The server did not answer in time.',
                    actions: [
                      CloudyButton(label: 'Try again', onPressed: _read),
                    ],
                  )
                : null,
            rowsIn: _sort,
          ),
          const _Heading('This cluster'),
          CloudyInfoTable(
            rows: [
              _state,
              if (_failed)
                const CloudyInfoRow.text(
                  key: 'Last answer',
                  text: '4 minutes ago',
                ),
              CloudyInfoRow(
                key: 'Address',
                value: _address,
                onCopy: () =>
                    Clipboard.setData(const ClipboardData(text: _address)),
              ),
              const CloudyInfoRow(
                key: 'Image',
                value: 'registry.acme.dev/platform/checkout/api:2026.12.3',
              ),
              const CloudyInfoRow.text(
                key: 'Access',
                text: 'Reads and deploys',
              ),
            ],
          ),
          const _Heading('Try'),
          CloudyBlock(
            children: [
              CloudyBlockRow.pressable(
                semanticLabel: 'Read without an answer',
                onPressed: () => _read(fails: true),
                child: const _RowLabel('Read without an answer'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(CloudySpace.inset),
            child: Text(
              'Everything here is invented.',
              style: CloudyType.note.copyWith(color: p.text4),
            ),
          ),
        ],
      ),
    );
  }
}

/// A page's head: the way back, the name, and what the page can do.
class _Head extends StatelessWidget {
  const _Head(this.name, {this.first = false, this.actions = const []});

  final String name;
  final bool first;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: first ? CloudySpace.text : CloudySpace.nested,
      end: CloudySpace.nested,
    ),
    child: Row(
      children: [
        if (!first)
          _HeadButton(
            label: 'Back',
            icon: CloudyIcons.arrowLeft,
            onPressed: () => Navigator.maybePop(context),
          ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (first ? CloudyType.title : CloudyType.name).copyWith(
                color: _palette(context).text,
              ),
            ),
          ),
        ),
        ...actions,
      ],
    ),
  );
}

class _HeadButton extends StatelessWidget {
  const _HeadButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final CloudyIcons icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CloudyPressable(
    semanticLabel: label,
    onPressed: onPressed,
    child: SizedBox.square(
      dimension: CloudyControls.hit,
      child: Center(
        child: IconTheme.merge(
          data: IconThemeData(color: _palette(context).text3),
          child: CloudyIcon(icon),
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CloudySpace.inset,
      CloudySpace.speaker,
      CloudySpace.inset,
      CloudySpace.nested,
    ),
    child: Semantics(
      header: true,
      child: Text(
        name,
        style: CloudyType.group.copyWith(color: _palette(context).text3),
      ),
    ),
  );
}

class _Named extends StatelessWidget {
  const _Named(this.name, {required this.note});

  final String name;
  final String note;

  @override
  Widget build(BuildContext context) {
    final p = _palette(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CloudyType.name.copyWith(color: p.text),
        ),
        Text(
          note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CloudyType.note.copyWith(color: p.text4),
        ),
      ],
    );
  }
}

class _RowLabel extends StatelessWidget {
  const _RowLabel(this.label, {this.value, this.opens = false});

  final String label;
  final String? value;
  final bool opens;

  @override
  Widget build(BuildContext context) {
    final p = _palette(context);
    return Row(
      spacing: CloudySpace.inset,
      children: [
        Expanded(
          child: Text(label, style: CloudyType.row.copyWith(color: p.text)),
        ),
        if (value case final value?)
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: CloudyType.note.copyWith(color: p.text4),
            ),
          ),
        if (opens)
          IconTheme.merge(
            data: IconThemeData(color: p.text4),
            child: const CloudyIcon(CloudyIcons.chevronRight),
          ),
      ],
    );
  }
}
