// The controls' screen: CloudyToggle, CloudySlider and a settings card's
// switch rows in a scrolling list, the surface every control with an Apple
// twin is checked on (Apple's own on iOS 26+, the package's elsewhere). Shown
// when the launch config (see bars.dart: the environment plus `bars.env` in
// the app's temp directory) sets CONTROLS=1. It picks the theme
// (CONTROL_THEME dark | light) and whether every control starts on
// (CONTROL_ON=1), so a device run can capture both states. Each change the
// app hears and each scroll's resting offset show as the receipt at the top
// and land in the log (on iOS also `controls.log` in the app's temp
// directory), for the iOS UI test and the host to read.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this launch shows the controls' screen.
bool controlsWanted(Map<String, String> config) => config['CONTROLS'] == '1';

/// How many sets of controls the list holds, so it scrolls on any phone.
const int controlSets = 4;

/// The controls' app.
class ControlsApp extends StatelessWidget {
  /// Constructs the app.
  const ControlsApp({super.key, this.dark = true, this.on = false});

  /// Whether the app runs dark.
  final bool dark;

  /// Whether every control starts on.
  final bool on;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildCloudyTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      home: ControlsPage(on: on),
    );
  }
}

/// The page: the receipt over the list of control sets.
class ControlsPage extends StatefulWidget {
  /// Constructs the page.
  const ControlsPage({super.key, this.on = false});

  /// Whether every control starts on.
  final bool on;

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
  String _receipt = 'none';

  // The simulator run reads it off the app's container; buffered, so a drag's
  // stream of changes never writes on the UI thread.
  IOSink? _log;

  @override
  void initState() {
    super.initState();
    if (Platform.isIOS) {
      _log = File('${Directory.systemTemp.path}/controls.log')
          .openWrite(mode: FileMode.append);
    }
  }

  @override
  void dispose() {
    unawaited(_log?.close());
    super.dispose();
  }

  void _hear(String what) {
    setState(() => _receipt = what);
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
                  children: [for (var i = 0; i < controlSets; i++) _set(i)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _set(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CloudyToggle(
            value: _toggles[i],
            label: 'Wi-Fi $i',
            onChanged: (v) {
              _toggles[i] = v;
              _hear('toggle $i ${v ? 'on' : 'off'}');
            },
          ),
          const SizedBox(height: CloudySpace.s5),
          CloudySlider(
            value: _sliders[i],
            onChanged: (v) {
              _sliders[i] = v;
              _hear('slider $i ${v.toStringAsFixed(1)}');
            },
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
