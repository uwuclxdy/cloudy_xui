// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The alert's screen: one button opening an alert with every role and a
// preferred action, one opening an alert with no cancel action, one opening a
// pair passing cancel last, and the last answer as the receipt. Apple's alert
// on iOS 26+, the package's modal elsewhere. Shown when the launch config (see
// bars.dart: the environment plus `bars.env` in the app's temp directory) sets
// ALERT=1; ALERT_THEME picks dark or light, ALERT_OPEN=1 opens the first alert
// at launch and ALERT_REVERSE=1 passes every alert's actions in reverse, so a
// run sees where cancel lands whatever the order passed. Each answer,
// each route pushed and the platform channel stats (Flutter's own stats,
// `cloudy_xui#presentAlert` among them) land in the log (on iOS also
// `alert.log` in the app's temp directory), for the iOS UI test and the host
// to read.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this launch shows the alert's screen.
bool alertWanted(Map<String, String> config) => config['ALERT'] == '1';

/// Every role, the preferred action among the normal ones.
const List<CloudyAlertAction<String>> alertActions = [
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
  CloudyAlertAction(label: 'Archive', value: 'archive'),
  CloudyAlertAction(label: 'Export', value: 'export', preferred: true),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

/// No cancel action: Escape and back leave it up.
const List<CloudyAlertAction<String>> alertNoCancel = [
  CloudyAlertAction(label: 'Keep', value: 'keep'),
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
];

/// Two actions, cancel passed last.
const List<CloudyAlertAction<String>> alertPair = [
  CloudyAlertAction(
    label: 'Delete',
    value: 'delete',
    role: CloudyAlertRole.destructive,
  ),
  CloudyAlertAction(
    label: 'Cancel',
    value: 'cancel',
    role: CloudyAlertRole.cancel,
  ),
];

/// Writes [line] to the log, and on iOS to `alert.log` in the temp
/// directory.
void alertLog(String line) {
  debugPrint(line);
  _append(line);
}

void _append(String text) {
  if (!Platform.isIOS) return;
  File('${Directory.systemTemp.path}/alert.log')
      .writeAsStringSync('$text\n', mode: FileMode.append, flush: true);
}

/// Logs each route the app's navigator pushes, so a run tells the drawn
/// alert (a route) from Apple's (none).
class AlertRouteLog extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      alertLog('XUI route push ${route.runtimeType}');
}

/// The alert's app.
class AlertApp extends StatelessWidget {
  /// Constructs the app.
  const AlertApp({
    super.key,
    this.dark = true,
    this.openAtLaunch = false,
    this.reverse = false,
  });

  /// Whether the app runs dark.
  final bool dark;

  /// Whether the first alert opens once the page is up.
  final bool openAtLaunch;

  /// Whether every alert gets its actions in reverse.
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => CloudyHitAreaRouter(child: child!),
      theme: buildCloudyTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      navigatorObservers: [AlertRouteLog()],
      home: AlertPage(openAtLaunch: openAtLaunch, reverse: reverse),
    );
  }
}

/// The page: the receipt over the buttons.
class AlertPage extends StatefulWidget {
  /// Constructs the page.
  const AlertPage({super.key, this.openAtLaunch = false, this.reverse = false});

  /// Whether the first alert opens once the page is up.
  final bool openAtLaunch;

  /// Whether every alert gets its actions in reverse.
  final bool reverse;

  @override
  State<AlertPage> createState() => _AlertPageState();
}

class _AlertPageState extends State<AlertPage> {
  String _receipt = 'none';

  @override
  void initState() {
    super.initState();
    if (widget.openAtLaunch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_open(alertActions));
      });
    }
  }

  Future<void> _open(List<CloudyAlertAction<String>> actions) async {
    alertLog('XUI alert open ${actions.length}');
    final picked = await showCloudyAlert<String>(
      context: context,
      title: 'Delete project?',
      message: 'Its 12 files go too.',
      actions: widget.reverse ? actions.reversed.toList() : actions,
    );
    alertLog('XUI alert picked $picked');
    if (mounted) setState(() => _receipt = '$picked');
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(CloudySpace.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CloudySpace.s4,
            children: [
              Text(
                'Last: $_receipt',
                style: CloudyType.sm.copyWith(color: p.text3),
              ),
              CloudyButton(
                label: 'Open alert',
                onPressed: () => _open(alertActions),
              ),
              CloudyButton(
                label: 'Open alert, no cancel',
                variant: CloudyButtonVariant.secondary,
                onPressed: () => _open(alertNoCancel),
              ),
              CloudyButton(
                label: 'Open pair',
                variant: CloudyButtonVariant.secondary,
                onPressed: () => _open(alertPair),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logs Flutter's platform channel stats (debug builds), each send's channel
/// and method among them, to `alert.log` beside the console.
void logAlertChannels() {
  debugProfilePlatformChannels = true;
  final print = debugPrint;
  debugPrint = (message, {wrapWidth}) {
    if (message != null && message.startsWith('Platform Channel Stats')) {
      _append(message);
    }
    print(message, wrapWidth: wrapWidth);
  };
}
