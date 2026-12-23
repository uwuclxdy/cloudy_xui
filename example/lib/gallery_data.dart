// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's data page: a production services dashboard. Stat cards and
// a requests chart over the usage meters and ring, then a filter bar over a
// sortable, selectable services table with its loading and failed states,
// paged, and a quiet incidents card. A popover on the filter bar opens once
// per app run, the way a one-time tip does.
import 'package:cloudy_xui/cloudy_xui.dart';
// The reading-order node is internal; the card's hand-built row needs it so
// a reader meets the text before the ring under a right-to-left direction.
// ignore: implementation_imports
import 'package:cloudy_xui/src/hit_area.dart' show CloudyReadingOrder;
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:material_ui/material_ui.dart';

enum _Status { live, degraded, paused }

typedef _Service = ({
  String name,
  String region,
  _Status status,
  int p99,
  int rps,
});

const List<_Service> _services = [
  (
    name: 'api-gateway',
    region: 'us-east-1',
    status: _Status.live,
    p99: 142,
    rps: 1840,
  ),
  (name: 'auth', region: 'us-east-1', status: _Status.live, p99: 88, rps: 960),
  (
    name: 'billing',
    region: 'eu-west-1',
    status: _Status.degraded,
    p99: 612,
    rps: 214,
  ),
  (
    name: 'checkout',
    region: 'eu-west-1',
    status: _Status.live,
    p99: 231,
    rps: 455,
  ),
  (
    name: 'image-resizer',
    region: 'ap-south-1',
    status: _Status.live,
    p99: 318,
    rps: 702,
  ),
  (
    name: 'ledger',
    region: 'us-east-1',
    status: _Status.live,
    p99: 97,
    rps: 388,
  ),
  (
    name: 'media-cdn',
    region: 'ap-south-1',
    status: _Status.live,
    p99: 64,
    rps: 3120,
  ),
  (
    name: 'notifications',
    region: 'us-east-1',
    status: _Status.paused,
    p99: 0,
    rps: 0,
  ),
  (
    name: 'reports',
    region: 'eu-west-1',
    status: _Status.paused,
    p99: 0,
    rps: 0,
  ),
  (
    name: 'scheduler',
    region: 'us-east-1',
    status: _Status.live,
    p99: 121,
    rps: 77,
  ),
  (
    name: 'search',
    region: 'ap-south-1',
    status: _Status.live,
    p99: 176,
    rps: 1290,
  ),
  (
    name: 'webhooks',
    region: 'eu-west-1',
    status: _Status.degraded,
    p99: 488,
    rps: 133,
  ),
];

const List<String> _regions = ['us-east-1', 'eu-west-1', 'ap-south-1'];

final List<CloudyFilter> _filterOptions = [
  for (final status in _Status.values)
    CloudyFilter(id: status, label: status.name),
  for (final region in _regions) CloudyFilter(id: region, label: region),
];

const int _pageSize = 5;

/// The apps whose filter bar tip has opened, keyed by the app's root
/// navigator, so the tip shows once per app rather than once per process.
final Expando<bool> _tipShownIn = Expando<bool>();

/// The chart's three ranges: the x labels and each series' values, in
/// thousands of requests a minute.
const List<(String, List<String>, List<double>, List<double>)> _ranges = [
  (
    '24h',
    ['00:00', '04:00', '08:00', '12:00', '16:00', '20:00'],
    [18.2, 12.4, 31.6, 44.1, 40.8, 27.3],
    [2.1, 1.4, 3.8, 5.2, 4.9, 3.1],
  ),
  (
    '7d',
    ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    [38.4, 41.2, 39.8, 44.6, 47.1, 29.3, 26.8],
    [4.2, 4.6, 3.9, 5.1, 5.6, 2.2, 1.8],
  ),
  (
    '30d',
    ['Oct 12', 'Oct 18', 'Oct 24', 'Oct 30', 'Nov 5', 'Nov 10'],
    [36.0, 38.9, 41.7, 40.2, 45.5, 48.2],
    [3.4, 3.9, 4.4, 4.1, 5.0, 5.3],
  ),
];

/// The data page.
class DataPage extends StatefulWidget {
  /// Constructs the page.
  const DataPage({super.key});

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  CloudyTableSort _sort = const CloudyTableSort(
    key: 'name',
    direction: CloudySortDirection.ascending,
  );
  Set<Object> _selected = {};
  final List<CloudyFilter> _filters = [
    _filterOptions[_Status.live.index],
    _filterOptions[_Status.degraded.index],
  ];
  String _query = '';
  int _page = 1;
  int _range = 1;
  int _tableState = 0;
  bool _actions = false;
  final CloudyPopoverController _tip = CloudyPopoverController();
  final LayerLink _tipLink = LayerLink();
  final Object _tipGroup = Object();

  @override
  void initState() {
    super.initState();
    final app = Navigator.of(context, rootNavigator: true);
    if (_tipShownIn[app] ?? false) return;
    _tipShownIn[app] = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(_tip.show);
    });
  }

  List<_Service> _visible() {
    final ids = {for (final f in _filters) f.id};
    final statuses = _Status.values.where(ids.contains).toSet();
    final regions = _regions.where(ids.contains).toSet();
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final s in _services)
        if ((statuses.isEmpty || statuses.contains(s.status)) &&
            (regions.isEmpty || regions.contains(s.region)) &&
            s.name.contains(query))
          s,
    ];
    int compare(_Service a, _Service b) => switch (_sort.key) {
      'region' => a.region.compareTo(b.region),
      'p99' => a.p99.compareTo(b.p99),
      'rps' => a.rps.compareTo(b.rps),
      _ => a.name.compareTo(b.name),
    };
    switch (_sort.direction) {
      case CloudySortDirection.ascending:
        shown.sort(compare);
      case CloudySortDirection.descending:
        shown.sort((a, b) => compare(b, a));
      case CloudySortDirection.none:
        break;
    }
    return shown;
  }

  /// Runs [verb] on the selected services: a toast naming how many, and the
  /// selection cleared.
  void _act(
    String verb, [
    CloudyToastVariant variant = CloudyToastVariant.info,
  ]) {
    final count = _selected.length;
    CloudyToast.show(
      context,
      variant: variant,
      title: '$verb $count ${count == 1 ? 'service' : 'services'}',
      message: _selected.join(', '),
    );
    setState(() => _selected = {});
  }

  void _setFilters(void Function() change) => setState(() {
    change();
    _page = 1;
  });

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final visible = _visible();
    final pages = (visible.length / _pageSize).ceil().clamp(1, 1 << 20);
    final page = _page.clamp(1, pages);
    final loaded = _tableState == 0;
    final onPage = visible.skip((page - 1) * _pageSize).take(_pageSize);
    final (_, xLabels, production, staging) = _ranges[_range];
    return GalleryPage(
      title: 'Services',
      subtitle: 'Production',
      cta: CloudyBarItem(
        label: 'Deploy',
        onPressed: () => CloudyToast.show(
          context,
          title: 'Deploy queued',
          message: 'api-gateway v3.2.2 goes out once its checks pass.',
        ),
      ),
      children: [
        CloudyBreadcrumb(
          // The trail lists only screens the gallery has: the root goes home.
          // The environment has no screen of its own; the top bar's subtitle
          // names it.
          items: const ['Acme', 'Services'],
          onSelected: (_) => Navigator.maybePop(context),
        ),
        GalleryGrid(
          minWidth: 160,
          children: const [
            CloudyStatCard(
              label: 'Requests a minute',
              value: '48k',
              delta: '6.1% vs last week',
              deltaTone: CloudyDeltaTone.up,
              sparkline: [
                Offset(0, 0.62),
                Offset(0.2, 0.55),
                Offset(0.4, 0.58),
                Offset(0.6, 0.4),
                Offset(0.8, 0.32),
                Offset(1, 0.22),
              ],
            ),
            CloudyStatCard(
              label: 'P99 latency',
              value: '182 ms',
              delta: '12 ms slower',
              deltaTone: CloudyDeltaTone.down,
              sparkline: [
                Offset(0, 0.7),
                Offset(0.25, 0.66),
                Offset(0.5, 0.5),
                Offset(0.75, 0.44),
                Offset(1, 0.3),
              ],
            ),
            CloudyStatCard(
              label: 'Error rate',
              value: '0.42%',
              delta: '0.08 pts lower',
              deltaTone: CloudyDeltaTone.up,
            ),
            CloudyStatCard(label: 'Deploys', value: '37', delta: 'this week'),
          ],
        ),
        CloudyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.s4,
            children: [
              Wrap(
                spacing: CloudySpace.s3,
                runSpacing: CloudySpace.s3,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const GalleryCardHead(
                    'Requests per minute',
                    detail: 'Thousands, both environments',
                  ),
                  CloudySegmented(
                    segments: [for (final (name, _, _, _) in _ranges) name],
                    selectedIndex: _range,
                    onSelected: (i) => setState(() => _range = i),
                  ),
                ],
              ),
              CloudyChart(
                semanticLabel: 'Requests per minute, production and staging',
                xLabels: xLabels,
                yAxis: const CloudyChartAxis(
                  min: 0,
                  max: 50,
                  title: 'k req/min',
                ),
                series: [
                  CloudyChartSeries(name: 'production', values: production),
                  CloudyChartSeries(name: 'staging', values: staging),
                ],
                legend: CloudyChartLegend.toggle,
              ),
            ],
          ),
        ),
        GalleryGrid(
          minWidth: 280,
          children: [
            const CloudyCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: CloudySpace.s4,
                children: [
                  GalleryCardHead(
                    'Cluster usage',
                    detail: 'prod-eu-1, 6 nodes',
                  ),
                  CloudyMeter(
                    label: 'Compute',
                    value: 0.64,
                    valueText: '6.4 / 10 vCPU',
                    semanticValue: '6.4 of 10 vCPU in use',
                  ),
                  CloudyMeter(
                    label: 'Memory',
                    value: 0.86,
                    valueText: '27.5 / 32 GB',
                    semanticValue: '27.5 of 32 GB in use',
                    variant: CloudyMeterVariant.warn,
                    limit: 0.8,
                    hint: 'Past 80%, new instances wait for the next node.',
                  ),
                  CloudyMeter(
                    label: 'Egress',
                    value: 0,
                    valueText: '–',
                    variant: CloudyMeterVariant.unknown,
                    hint: 'The billing export has not reported today.',
                  ),
                ],
              ),
            ),
            CloudyCard(
              child: CloudyReadingOrder(
                child: Row(
                  spacing: CloudySpace.s5,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: CloudySpace.s2,
                        children: [
                          const GalleryCardHead(
                            'Build minutes',
                            detail: '1,860 of 3,000 this cycle',
                          ),
                          Text(
                            'Resets on Dec 1.',
                            style: CloudyType.sm.copyWith(color: p.text3),
                          ),
                        ],
                      ),
                    ),
                    const CloudyRing(
                      value: 0.62,
                      semanticLabel: 'Build minutes',
                      semanticValue: '62 percent used',
                      valueText: '62%',
                      label: 'used',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'Services',
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CloudySpace.s2,
              children: [
                Expanded(
                  child: CloudyFilterBar(
                    filters: _filters,
                    options: _filterOptions,
                    onAdd: (f) => _setFilters(() => _filters.add(f)),
                    onRemove: (f) => _setFilters(
                      () => _filters.removeWhere((x) => x.id == f.id),
                    ),
                    onSearchChanged: (q) => _setFilters(() => _query = q),
                    searchPlaceholder: 'Search services',
                    searchLabel: 'Search services',
                  ),
                ),
                TapRegion(
                  groupId: _tipGroup,
                  child: CompositedTransformTarget(
                    link: _tipLink,
                    child: OverlayPortal(
                      controller: _tip,
                      overlayChildBuilder: (context) => _Tip(
                        link: _tipLink,
                        group: _tipGroup,
                        onDismiss: () => setState(_tip.hide),
                      ),
                      child: CloudyButton(
                        icon: CloudyIcons.info,
                        semanticLabel: 'About filters',
                        variant: CloudyButtonVariant.secondary,
                        onPressed: () => setState(_tip.toggle),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: CloudySpace.s3,
              runSpacing: CloudySpace.s3,
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CloudySegmented(
                  segments: const ['Loaded', 'Loading', 'Failed'],
                  selectedIndex: _tableState,
                  onSelected: (i) => setState(() {
                    _tableState = i;
                    // No rows to act on: nothing stays selected behind the
                    // load state, and the Actions menu has nothing to open on.
                    if (i != 0) {
                      _selected = {};
                      _actions = false;
                    }
                  }),
                ),
                CloudyMenu(
                  open: _actions,
                  onOpenChanged: (open) => setState(() => _actions = open),
                  semanticLabel: 'Actions for selected services',
                  anchor: CloudyButton(
                    label: _selected.isEmpty
                        ? 'Actions'
                        : 'Actions (${_selected.length})',
                    variant: CloudyButtonVariant.secondary,
                    onPressed: _selected.isEmpty
                        ? null
                        : () => setState(() => _actions = !_actions),
                  ),
                  items: [
                    CloudyMenuItem(
                      label: 'Restart',
                      icon: CloudyIcons.refresh,
                      onPressed: () => _act('Restarting'),
                    ),
                    CloudyMenuItem(
                      label: 'Export CSV',
                      icon: CloudyIcons.download,
                      onPressed: () => _act('Exported'),
                    ),
                    const CloudyMenuDivider(),
                    CloudyMenuItem(
                      label: 'Pause',
                      danger: true,
                      onPressed: () =>
                          _act('Pausing', CloudyToastVariant.warning),
                    ),
                  ],
                ),
              ],
            ),
            CloudyDataTable(
              columns: const [
                CloudyTableColumn(label: 'Service', sortKey: 'name'),
                CloudyTableColumn(label: 'Region', sortKey: 'region'),
                CloudyTableColumn(label: 'Status'),
                CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
                CloudyTableColumn(
                  label: 'Req/s',
                  numeric: true,
                  sortKey: 'rps',
                ),
              ],
              rows: [for (final s in onPage) _row(s, p)],
              sort: _sort,
              onSortChanged: (next) => setState(() => _sort = next),
              selected: _selected,
              onSelectionChanged: (next) => setState(() => _selected = next),
              loading: _tableState == 1,
              loadingLabel: 'Loading services',
              failure: _tableState == 2
                  ? CloudyCallout(
                      variant: CloudyCalloutVariant.danger,
                      title: "Couldn't load services",
                      body: 'The metrics API timed out after 30 seconds.',
                      actions: [
                        CloudyButton(
                          label: 'Retry',
                          variant: CloudyButtonVariant.secondary,
                          onPressed: () => setState(() => _tableState = 0),
                        ),
                      ],
                    )
                  : null,
              empty: const CloudyEmptyState(
                icon: CloudyIcons.search,
                title: 'No services match',
                lede: 'Remove a filter or search for another name.',
              ),
              rowsIn: (_sort.key, _sort.direction, page),
            ),
            CloudyPagination(
              // The pager stays mounted while the table loads or fails, on
              // the one page the table shows: none of its rows.
              page: loaded ? page : 1,
              pageSize: _pageSize,
              total: loaded ? visible.length : 0,
              noun: 'services',
              onPageChanged: (next) {
                if (!loaded) return;
                setState(() => _page = next);
              },
            ),
          ],
        ),
        const CloudyCard(
          child: CloudyEmptyState(
            icon: CloudyIcons.success,
            title: 'No open incidents',
            lede: 'The last one closed 3 days ago, after 14 minutes.',
          ),
        ),
      ],
    );
  }

  CloudyTableRow _row(_Service s, CloudyPalette p) {
    final mono = CloudyType.data.copyWith(color: p.text2);
    final paused = s.status == _Status.paused;
    return CloudyTableRow(
      key: s.name,
      selectLabel: 'Select ${s.name}',
      cells: [
        Text(s.name, style: CloudyType.base.copyWith(color: p.text)),
        Text(s.region, style: mono),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CloudyTag(
            s.status.name,
            dot: true,
            variant: switch (s.status) {
              _Status.live => CloudyTagVariant.success,
              _Status.degraded => CloudyTagVariant.warning,
              _Status.paused => CloudyTagVariant.standard,
            },
          ),
        ),
        Text(paused ? '–' : '${s.p99} ms', style: mono),
        Text(paused ? '–' : '${s.rps}', style: mono),
      ],
    );
  }
}

/// The one-time tip hung under the filter bar's info button.
class _Tip extends StatelessWidget {
  const _Tip({
    required this.link,
    required this.group,
    required this.onDismiss,
  });

  final LayerLink link;
  final Object group;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Positioned(
      width: 280,
      child: CompositedTransformFollower(
        link: link,
        targetAnchor: Alignment.bottomRight,
        followerAnchor: Alignment.topRight,
        offset: const Offset(0, CloudySpace.s1),
        child: TapRegion(
          groupId: group,
          onTapOutside: (_) => onDismiss(),
          child: CloudyPopover(
            origin: AlignmentDirectional.topEnd,
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.s4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s2,
                children: [
                  Text(
                    'Filters follow you',
                    style: CloudyType.base.copyWith(
                      fontWeight: CloudyType.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    'Status and region chips stay set when you switch '
                    'environments. Search narrows within them.',
                    style: CloudyType.sm.copyWith(color: p.text2),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: CloudyButton(
                      label: 'Got it',
                      size: CloudyButtonSize.sm,
                      onPressed: onDismiss,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
