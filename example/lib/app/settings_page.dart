// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The settings, in groups under their names.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/picks.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:cloudy_xui_example/app/voice.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Which theme the person picks.
enum LookTheme {
  /// Whatever the phone wears.
  phone('Phone'),

  /// The light one.
  light('Light'),

  /// The dark one.
  dark('Dark');

  const LookTheme(this.label);

  /// What it is called.
  final String label;
}

/// How the app looks. It lives over the pages, because it changes all of them.
class Look extends ChangeNotifier with WidgetsBindingObserver {
  /// Starts in the dark or the light theme, with Caret.
  Look({bool dark = true}) : _theme = dark ? LookTheme.dark : LookTheme.light {
    WidgetsBinding.instance.addObserver(this);
  }

  LookTheme _theme;
  bool _caret = true;

  /// The picked theme.
  LookTheme get theme => _theme;
  set theme(LookTheme value) {
    _theme = value;
    notifyListeners();
  }

  /// Whether it wears the dark theme.
  bool get dark => switch (_theme) {
    LookTheme.phone =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark,
    LookTheme.light => false,
    LookTheme.dark => true,
  };

  @override
  void didChangePlatformBrightness() {
    if (_theme == LookTheme.phone) notifyListeners();
  }

  /// Whether the mascot marks the sessions.
  bool get caret => _caret;
  set caret(bool value) {
    _caret = value;
    notifyListeners();
  }

  /// The one way the mascot goes while his eye writes; null takes all of them
  /// in turn.
  CloudyCaretWay? get way => _way;
  CloudyCaretWay? _way;
  set way(CloudyCaretWay? value) {
    _way = value;
    notifyListeners();
  }

  /// The ways he may go.
  Set<CloudyCaretWay> get ways => switch (_way) {
    null => CloudyCaretWay.values.toSet(),
    final way => {way},
  };

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// The tab with the settings.
class SettingsPage extends StatefulWidget {
  /// Constructs the page.
  const SettingsPage(this.studio, {required this.look, super.key});

  /// The app's store.
  final Studio studio;

  /// How the app looks.
  final Look look;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _asks = true;
  bool _fails = true;
  bool _low = false;
  double _speed = 1;
  double _keep = 30;

  // Every way of the mascot.
  static const String _all = 'all';

  static const String _address = 'studio-pc.holt-lamps.example:8443';

  List<Widget> _groups() => [
    CloudyGroup(
      'Notifications',
      leading: const CloudyIcon(CloudyIcons.bell),
      children: [
        CloudySettingRow(
          label: 'A session waits',
          description: 'Also when the app is closed',
          value: _asks,
          onChanged: (on) => setState(() => _asks = on),
        ),
        CloudySettingRow(
          label: 'A session stops',
          value: _fails,
          onChanged: (on) => setState(() => _fails = on),
        ),
        CloudySettingRow(
          label: 'An account is nearly used up',
          value: _low,
          onChanged: (on) => setState(() => _low = on),
        ),
      ],
    ),
    CloudyGroup(
      'Look',
      leading: const CloudyIcon(CloudyIcons.sun),
      children: [
        CloudySettingRow(
          label: 'Theme',
          control: CloudySegmented(
            segments: [for (final theme in LookTheme.values) theme.label],
            selectedIndex: widget.look.theme.index,
            onSelected: (i) => widget.look.theme = LookTheme.values[i],
          ),
        ),
        CloudySettingRow(
          label: 'Show Caret',
          value: widget.look.caret,
          onChanged: (on) => widget.look.caret = on,
        ),
        CloudySettingRow(
          label: 'When his eye writes',
          enabled: widget.look.caret,
          control: CloudySelect<Object>(
            semanticLabel: 'When his eye writes',
            value: widget.look.way ?? _all,
            options: const [
              CloudySelectOption(
                value: _all,
                label: 'All in turn',
                note: 'Another way for each answer',
              ),
              CloudySelectOption(
                value: CloudyCaretWay.ducks,
                label: 'He ducks',
                note: 'Behind his own eye',
              ),
              CloudySelectOption(
                value: CloudyCaretWay.backsOut,
                label: 'He backs out',
                note: 'Over the edge of the screen',
              ),
              CloudySelectOption(
                value: CloudyCaretWay.isWiped,
                label: 'He is wiped off',
                note: 'And typed again at the end',
              ),
            ],
            onChanged: (way) =>
                widget.look.way = way is CloudyCaretWay ? way : null,
          ),
        ),
      ],
    ),
    CloudyGroup(
      'New sessions',
      leading: const CloudyIcon(CloudyIcons.terminal),
      children: [
        CloudySettingRow(
          label: 'Model',
          control: CloudySelect<int>(
            semanticLabel: 'Model',
            value: widget.studio.model.value,
            options: [
              for (final (i, model) in models.indexed)
                CloudySelectOption(
                  value: i,
                  label: model.name,
                  note: model.note,
                  leading: CloudyStrength(models.length - i),
                ),
            ],
            onChanged: (i) => widget.studio.model.value = i,
          ),
        ),
        CloudySettingRow(
          label: 'Keep ended ones for',
          slider: CloudySlider(
            value: _keep,
            min: 5,
            max: 90,
            step: 5,
            format: (days) => '${days.round()} days',
            onChanged: (days) => setState(() => _keep = days),
          ),
        ),
      ],
    ),
    CloudyGroup(
      'Speech',
      leading: const CloudyIcon(CloudyIcons.mic),
      children: [
        // The same ones the microphone of a box asks for.
        ...VoiceModels.phone.rows,
        CloudySettingRow(
          label: 'Reads answers at',
          slider: CloudySlider(
            value: _speed,
            min: 0.5,
            max: 2,
            step: 0.1,
            format: (speed) => '${speed.toStringAsFixed(1)} x',
            onChanged: (speed) => setState(() => _speed = speed),
          ),
        ),
      ],
    ),
    CloudyGroup(
      'Computer',
      leading: const CloudyIcon(CloudyIcons.screen),
      children: [
        const CloudyRow('Name', value: 'studio-pc'),
        CloudyInfoTable(
          rows: [
            CloudyInfoRow(
              key: 'Address',
              value: _address,
              onCopy: () =>
                  Clipboard.setData(const ClipboardData(text: _address)),
            ),
          ],
        ),
        CloudySettingRow(
          label: 'Connected',
          description: 'Off, sessions stand still and nothing is sent',
          value: widget.studio.online.value,
          onChanged: (on) => widget.studio.online.value = on,
        ),
      ],
    ),
    // On the page itself: a card of one row would look like another bar over the
    // tabs.
    const Padding(
      padding: EdgeInsets.symmetric(
        // In line with the rows of the trays.
        horizontal: CloudySpace.nested,
        vertical: CloudySpace.speaker,
      ),
      child: CloudyRow(
        'Version',
        leading: CloudyBigCaret(
          size: CloudyControls.mark,
          fallback: CloudyIcon(CloudyIcons.info),
        ),
        note: 'Build 7c04d1e',
        value: '1.4.0',
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: const CloudyTopBar(title: 'Settings'),
    body: (context, padding) => ListenableBuilder(
      listenable: Listenable.merge([
        widget.look,
        widget.studio.online,
        widget.studio.model,
        VoiceModels.phone,
      ]),
      builder: (context, _) {
        final groups = _groups();
        return ListView.separated(
          padding: padding,
          itemCount: groups.length,
          separatorBuilder: (_, _) =>
              const SizedBox(height: CloudySpace.between),
          itemBuilder: (_, i) => groups[i],
        );
      },
    ),
  );
}
