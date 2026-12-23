// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The controls' screen: six CloudySelects (one taking each pick, one refusing
// every pick, one invalid, one disabled and invalid, two in setting rows),
// CloudyButton in every tier, state, size and form, a pager, a settings card
// holding the Beta features switch (a switch on a page or a card alone is a
// setting row), a CloudySegmented of three segments, then settings cards of
// switch rows and a slider row, and last a CloudySpinner and a CloudyProgress
// on the page and on a card and a settings card holding the Syncing switch
// busy, in a scrolling list: the surface every control
// with an Apple twin is checked on (Apple's own on iOS 26+, the package's
// elsewhere). Shown when the launch config (see bars.dart: the environment
// plus `bars.env` in the app's temp directory) sets CONTROLS=1. It picks the
// theme (CONTROL_THEME, dark or light), whether every control starts on
// (CONTROL_ON=1), so a device run can capture both states, whether the
// selects lead the list (CONTROL_SELECTS=top) and whether the spinners and
// bars do (CONTROL_BUSY=top; before the selects when both are set) instead of
// ending it, so a capture finds them on the first screen, after how many
// seconds the first select's options turn round (CONTROL_REORDER) or the app
// sets it to Staging itself (CONTROL_RESET), every how many seconds the
// progress bars step on by a fifth (CONTROL_PROGRESS), and whether each move
// of keyboard focus logs the focused node's window rect (CONTROL_FOCUS=1), so
// a device run compares the Tab order across builds, and whether a select and
// a button inside a CloudyField, and a slider in a settings card, lead the
// list (CONTROL_FIELD=1), so a device run reaches a control under a merging
// field and the card's slider early. Each change the app
// hears and each scroll's resting offset show as the receipt at the top and
// land in the log (on iOS also `controls.log` in the app's temp directory),
// for the iOS UI test and the host to read; the log also gets the control
// sizes the glass probe answered with, each progress value the app sets, and
// how many of Apple's controls of each kind the built list holds once it
// settled.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
// The probe's control sizes are internal; the device run logs them.
// ignore: implementation_imports
import 'package:cloudy_xui/src/glass.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this launch shows the controls' screen.
bool controlsWanted(Map<String, String> config) => config['CONTROLS'] == '1';

/// How many sets of controls the list holds, so it scrolls on any phone.
const int controlSets = 4;

/// The environments the selects offer; Development takes no pick.
const List<CloudySelectOption<String>> environments = [
  CloudySelectOption(value: 'production', label: 'Production'),
  CloudySelectOption(value: 'staging', label: 'Staging'),
  CloudySelectOption(
    value: 'development',
    label: 'Development',
    enabled: false,
  ),
  CloudySelectOption(value: 'local', label: 'Local'),
];

/// The controls' app.
class ControlsApp extends StatelessWidget {
  /// Constructs the app.
  const ControlsApp({
    super.key,
    this.dark = true,
    this.on = false,
    this.selectsFirst = false,
    this.busyFirst = false,
    this.reorderAfter,
    this.resetAfter,
    this.progressEvery,
    this.focusLog = false,
    this.fields = false,
  });

  /// Whether the app runs dark.
  final bool dark;

  /// Whether every control starts on.
  final bool on;

  /// Whether the selects lead the list.
  final bool selectsFirst;

  /// Whether the spinners and bars lead the list, before the selects when
  /// both do.
  final bool busyFirst;

  /// When the first select's options turn round, if ever.
  final Duration? reorderAfter;

  /// When the app sets the first select to Staging itself, if ever.
  final Duration? resetAfter;

  /// How often the progress bars step on, if ever.
  final Duration? progressEvery;

  /// Whether each focus move logs the focused node's rect.
  final bool focusLog;

  /// Whether field-wrapped controls lead the list.
  final bool fields;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => CloudyHitAreaRouter(child: child!),
      theme: buildCloudyTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      home: ControlsPage(
        on: on,
        selectsFirst: selectsFirst,
        busyFirst: busyFirst,
        reorderAfter: reorderAfter,
        resetAfter: resetAfter,
        progressEvery: progressEvery,
        focusLog: focusLog,
        fields: fields,
      ),
    );
  }
}

/// The progress bars' first value.
const double firstProgress = 0.4;

/// The value the bars step to from [value]: a fifth on, from full back to a
/// fifth.
double nextProgress(double value) {
  final next = ((value * 5).round() + 1) / 5;
  return next > 1 ? 0.2 : next;
}

/// The page: the receipt over the list of control sets.
class ControlsPage extends StatefulWidget {
  /// Constructs the page.
  const ControlsPage({
    super.key,
    this.on = false,
    this.selectsFirst = false,
    this.busyFirst = false,
    this.reorderAfter,
    this.resetAfter,
    this.progressEvery,
    this.focusLog = false,
    this.fields = false,
  });

  /// Whether every control starts on.
  final bool on;

  /// Whether the selects lead the list.
  final bool selectsFirst;

  /// Whether the spinners and bars lead the list, before the selects when
  /// both do.
  final bool busyFirst;

  /// When the first select's options turn round, if ever, so a device run
  /// can change them under Apple's open menu.
  final Duration? reorderAfter;

  /// When the app sets the first select to Staging itself, if ever: a form
  /// reset, which lays the select out before native reports.
  final Duration? resetAfter;

  /// How often the progress bars step on, if ever, so a device run sees
  /// native follow each value the app sets.
  final Duration? progressEvery;

  /// Whether each focus move logs the focused node's window rect.
  final bool focusLog;

  /// Whether a select, a slider and a button inside a CloudyField lead the
  /// list.
  final bool fields;

  @override
  State<ControlsPage> createState() => _ControlsPageState();
}

class _ControlsPageState extends State<ControlsPage> {
  late final List<bool> _toggles = List.filled(controlSets, widget.on);
  late final List<double> _sliders = List.filled(
    controlSets,
    widget.on ? 80 : 30,
  );
  late final List<bool> _rows = List.filled(controlSets, widget.on);
  late bool _bare = widget.on;
  int _segment = 0;
  String _environment = 'production';
  bool _reordered = false;
  String _rowEnvironment = 'production';
  String _fieldEnvironment = 'production';
  double _fieldSlider = 30;
  String _receipt = 'none';
  int _page = 1;
  double _progress = firstProgress;

  // The simulator run reads it off the app's container; buffered, so a drag's
  // stream of changes never writes on the UI thread.
  IOSink? _log;
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    if (Platform.isIOS) {
      _log = File('${Directory.systemTemp.path}/controls.log')
          .openWrite(mode: FileMode.append);
    }
    if (widget.reorderAfter case final after?) {
      _timers.add(
        Timer(after, () {
          setState(() => _reordered = true);
          _record('select environment reordered');
        }),
      );
    }
    if (widget.resetAfter case final after?) {
      _timers.add(
        Timer(after, () {
          setState(() => _environment = 'staging');
          _record('select environment reset staging');
        }),
      );
    }
    if (widget.progressEvery case final every?) {
      _record('progress ${_progress.toStringAsFixed(2)}');
      _timers.add(
        Timer.periodic(every, (_) {
          setState(() => _progress = nextProgress(_progress));
          _record('progress ${_progress.toStringAsFixed(2)}');
        }),
      );
    }
    unawaited(_logProbe());
    if (widget.focusLog) FocusManager.instance.addListener(_logFocus);
  }

  // Where keyboard focus sits, as the window rect of the focused node's
  // widget, so two builds' Tab orders compare by geometry.
  void _logFocus() {
    final box = FocusManager.instance.primaryFocus?.context?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    String n(double v) => v.toStringAsFixed(1);
    _record(
      'focus ${n(rect.left)},${n(rect.top)} ${n(rect.width)}x${n(rect.height)}',
    );
  }

  // What the probe measured, before any view reports its own size, and,
  // once the screen settled, how many of Apple's controls of each kind it
  // holds.
  Future<void> _logProbe() async {
    await cloudyGlassProbed();
    if (!mounted) return;
    final sizes = [
      for (final MapEntry(:key, :value) in cloudyControlSizes.entries)
        '$key=${value.width}x${value.height}',
    ];
    _record(
      'probe available=${CloudyGlassSupport.instance.available} '
      'sizes ${sizes.join(' ')}',
    );
    _timers.add(Timer(const Duration(seconds: 3), _logViews));
  }

  void _logViews() {
    final kinds = <String, int>{};
    void visit(Element element) {
      if (element.widget case UiKitView(
        viewType: 'cloudy_xui/control',
        creationParams: {'kind': final String kind},
      )) {
        kinds[kind] = (kinds[kind] ?? 0) + 1;
      }
      element.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    final counts = [
      for (final MapEntry(:key, :value) in kinds.entries) '$key=$value',
    ];
    _record('native views ${counts.isEmpty ? 'none' : counts.join(' ')}');
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_logFocus);
    for (final timer in _timers) {
      timer.cancel();
    }
    unawaited(_log?.close());
    super.dispose();
  }

  void _hear(String what) {
    setState(() => _receipt = what);
    _record(what);
  }

  // Logs [what] without moving the receipt.
  void _record(String what) {
    final line = 'XUI control $what';
    debugPrint(line);
    _log?.writeln(line);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(CloudySpace.s5),
              child: Text(
                'Last: $_receipt',
                style: CloudyType.sm.copyWith(color: p.text3),
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (end) {
                  _hear('scroll=${end.metrics.pixels.toStringAsFixed(1)}');
                  return false;
                },
                child: ListView(
                  padding: const EdgeInsets.all(CloudySpace.s5),
                  children: [
                    if (widget.fields) _fields(),
                    // The busy row before the selects when both lead, so a
                    // first-screen capture holds both kinds of control.
                    if (widget.busyFirst) _busy(),
                    if (widget.selectsFirst) _selects(),
                    _buttons(),
                    Padding(
                      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
                      child: CloudySettingsCard(
                        rows: [
                          CloudySettingRow(
                            key: const ValueKey('controlsBareToggle'),
                            label: 'Beta features',
                            value: _bare,
                            onChanged: (v) {
                              setState(() => _bare = v);
                              _hear('toggle bare ${v ? 'on' : 'off'}');
                            },
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: CloudySegmented(
                          segments: const ['Day', 'Week', 'Month'],
                          selectedIndex: _segment,
                          onSelected: (i) {
                            _segment = i;
                            _hear('segmented $i');
                          },
                        ),
                      ),
                    ),
                    for (var i = 0; i < controlSets; i++) _set(i),
                    if (!widget.selectsFirst) _selects(),
                    // Last by default, so every other control keeps the
                    // place device runs read it at.
                    if (!widget.busyFirst) _busy(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A select taking each pick, one refusing every pick (the app keeps its
  /// value, so the select snaps back), an invalid one, a disabled invalid
  /// one and two in setting rows (one invalid); the first three and the
  /// first row's log their own
  /// laid-out size whenever it changes, for a text-size run, without moving
  /// the receipt.
  Widget _selects() {
    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CloudySpace.s3,
        children: [
          _SizeLog(
            name: 'environment',
            onSize: _record,
            child: CloudySelect<String>(
              value: _environment,
              options: _reordered
                  ? environments.reversed.toList()
                  : environments,
              semanticLabel: 'Environment',
              onChanged: (value) {
                _environment = value;
                _hear('select environment $value');
              },
            ),
          ),
          _SizeLog(
            name: 'locked',
            onSize: _record,
            child: CloudySelect<String>(
              value: 'staging',
              options: environments,
              semanticLabel: 'Locked environment',
              onChanged: (value) => _hear('select locked refused $value'),
            ),
          ),
          _SizeLog(
            name: 'invalid',
            onSize: _record,
            child: CloudySelect<String>(
              value: 'local',
              options: environments,
              semanticLabel: 'Invalid environment',
              invalid: true,
              onChanged: (value) => _hear('select invalid $value'),
            ),
          ),
          const CloudySelect<String>(
            value: 'local',
            options: environments,
            semanticLabel: 'Disabled invalid environment',
            invalid: true,
            onChanged: null,
          ),
          CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Row environment',
                control: _SizeLog(
                  name: 'row',
                  onSize: _record,
                  child: CloudySelect<String>(
                    value: _rowEnvironment,
                    options: environments,
                    semanticLabel: 'Row environment',
                    onChanged: (value) {
                      _rowEnvironment = value;
                      _hear('select row $value');
                    },
                  ),
                ),
              ),
              CloudySettingRow(
                label: 'Invalid row environment',
                control: CloudySelect<String>(
                  value: 'local',
                  options: environments,
                  semanticLabel: 'Invalid row environment',
                  invalid: true,
                  onChanged: (value) => _hear('select invalid row $value'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A select and a button inside a CloudyField, which merges its label, the
  /// control and its hint into one node, then the workers slider in a
  /// settings card: a field holds inputs and selects, never a slider.
  Widget _fields() {
    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CloudySpace.s5,
        children: [
          CloudyField(
            label: 'Field select',
            hint: 'Where it deploys.',
            child: Align(
              alignment: Alignment.centerLeft,
              child: CloudySelect<String>(
                value: _fieldEnvironment,
                options: environments,
                onChanged: (value) {
                  setState(() => _fieldEnvironment = value);
                  _hear('select field $value');
                },
              ),
            ),
          ),
          CloudyField(
            label: 'Field button',
            hint: 'Ships the build.',
            child: Align(
              alignment: Alignment.centerLeft,
              child: CloudyButton(
                label: 'Deploy',
                onPressed: () => _hear('button field'),
              ),
            ),
          ),
          CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Workers',
                description: 'How many run at once.',
                slider: CloudySlider(
                  value: _fieldSlider,
                  onChanged: (value) {
                    setState(() => _fieldSlider = value);
                    _hear('slider workers ${value.toStringAsFixed(1)}');
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A spinner and a progress bar on the page, then on a card.
  Widget _busy() {
    Widget pair(String where) => Row(
      spacing: CloudySpace.s5,
      children: [
        CloudySpinner(semanticLabel: 'Loading $where'),
        Expanded(
          child: CloudyProgress(
            value: _progress,
            semanticLabel: 'Uploading $where',
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CloudySpace.s5,
        children: [
          pair('page'),
          CloudyCard(child: pair('card')),
          // Held busy for good: a device run taps it and the receipt hears
          // nothing.
          CloudySettingsCard(
            rows: [
              CloudySettingRow(
                key: const ValueKey('controlsBusyToggle'),
                label: 'Syncing',
                value: true,
                busy: true,
                onChanged: (v) => _hear('toggle busy ${v ? 'on' : 'off'}'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Every tier enabled and disabled, a loading one, the three sizes, the
  /// icon forms and a pager.
  Widget _buttons() {
    CloudyButton tier(CloudyButtonVariant variant, {required bool enabled}) {
      final name =
          '${variant.name[0].toUpperCase()}${variant.name.substring(1)}';
      return CloudyButton(
        label: enabled ? name : '$name off',
        variant: variant,
        onPressed: enabled ? () => _hear('button ${variant.name}') : null,
      );
    }

    Widget row(List<Widget> children) => Wrap(
      spacing: CloudySpace.s2,
      runSpacing: CloudySpace.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CloudySpace.s3,
        children: [
          row([
            for (final variant in CloudyButtonVariant.values)
              tier(variant, enabled: true),
          ]),
          row([
            for (final variant in CloudyButtonVariant.values)
              tier(variant, enabled: false),
          ]),
          row([
            for (final size in CloudyButtonSize.values)
              CloudyButton(
                label: 'Size ${size.name}',
                size: size,
                onPressed: () => _hear('button ${size.name}'),
              ),
          ]),
          row([
            CloudyButton(
              label: 'Saving',
              variant: CloudyButtonVariant.fill,
              loading: true,
              onPressed: () => _hear('button saving'),
            ),
            CloudyButton(
              label: 'Copy',
              icon: CloudyIcons.copy,
              onPressed: () => _hear('button copy'),
            ),
            CloudyButton(
              icon: CloudyIcons.settings,
              semanticLabel: 'Settings',
              onPressed: () => _hear('button settings'),
            ),
          ]),
          CloudyPagination(
            page: _page,
            pageSize: 5,
            total: 12,
            noun: 'rows',
            onPageChanged: (page) {
              setState(() => _page = page);
              _hear('page $page');
            },
          ),
        ],
      ),
    );
  }

  Widget _set(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Wi-Fi $i',
                value: _toggles[i],
                onChanged: (v) {
                  _toggles[i] = v;
                  _hear('toggle $i ${v ? 'on' : 'off'}');
                },
              ),
              CloudySettingRow(
                label: 'Volume $i',
                slider: CloudySlider(
                  value: _sliders[i],
                  format: (v) => '${v.round()}%',
                  onChanged: (v) {
                    _sliders[i] = v;
                    _hear('slider $i ${v.toStringAsFixed(1)}');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: CloudySpace.s5),
          CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Notifications $i',
                description: 'Alerts for builds and deploys.',
                value: _rows[i],
                onChanged: (v) {
                  _rows[i] = v;
                  _hear('row $i ${v ? 'on' : 'off'}');
                },
              ),
              CloudySettingRow(
                label: 'Paused $i',
                value: false,
                onChanged: null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Reports [child]'s laid-out size as `select <name> size WxH` whenever it
/// changes, so a device run reads a text-size flip off the log.
class _SizeLog extends StatefulWidget {
  const _SizeLog({
    required this.name,
    required this.onSize,
    required this.child,
  });

  final String name;
  final ValueChanged<String> onSize;
  final Widget child;

  @override
  State<_SizeLog> createState() => _SizeLogState();
}

class _SizeLogState extends State<_SizeLog> {
  Size? _logged;

  void _report(Duration _) {
    final size = mounted ? context.size : null;
    if (size == null || size == _logged) return;
    _logged = size;
    widget.onSize(
      'select ${widget.name} size '
      '${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_report);
    return NotificationListener<SizeChangedLayoutNotification>(
      // The change lands mid-layout, where a rebuild waits for a frame no one
      // schedules when it was the last one (a select's own size report).
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback(_report);
        return true;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
  }
}
