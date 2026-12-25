// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A small app for a home server, built from groups, rows, cards, folds and
// tabs: its first page, its settings, its backups and its
// files. Each page keeps its own state the way an app would.
//
// PLACEHOLDER(copy): every word on these pages.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

CloudyPalette _paletteOf(BuildContext context) =>
    CloudyTokens.of(context).palette;

/// The first page: one card for each place, each saying what matters there.
class ShowRows extends StatelessWidget {
  /// Constructs the page.
  const ShowRows({super.key});

  void _open(BuildContext context, Object from, Widget page) => Navigator.push(
    context,
    CloudyPageRoute<void>(from: from, builder: (_) => page),
  );

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: WayBack(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.text),
        child: CloudyCardTitle(
          'attic',
          large: true,
          pills: const [Text('Up for 41 days')],
        ),
      ),
    ),
    body: (context, padding) => ListView(
      padding: padding,
      children: _spaced([
        CloudyShortcutCard(
          'Backups',
          id: 'backups',
          leading: const CloudyIcon(CloudyIcons.upload),
          figure: '1 has failed',
          aside: '4 h ago',
          line: 'photos: the disk is full',
          tone: CloudyTone.stopped,
          onPressed: () => _open(context, 'backups', const BackupsPage()),
        ),
        CloudyShortcutCard(
          'Files',
          id: 'files',
          leading: const CloudyIcon(CloudyIcons.folder),
          figure: '1.2 TB free',
          child: const CloudyMeter(
            label: 'Used',
            value: 0.7,
            valueText: '2.8 of 4 TB',
          ),
          onPressed: () => _open(context, 'files', const FilesPage()),
        ),
        CloudyShortcutCard(
          'Settings',
          id: 'settings',
          leading: const CloudyIcon(CloudyIcons.settings),
          figure: 'All set',
          line: 'Checks for updates every night',
          onPressed: () => _open(context, 'settings', const ServerSettings()),
        ),
      ]),
    ),
  );
}

List<Widget> _spaced(List<Widget> blocks) => [
  for (final block in blocks)
    Padding(
      key: block.key == null ? null : ValueKey<Key>(block.key!),
      padding: const EdgeInsets.only(bottom: CloudySpace.between),
      child: block,
    ),
];

class _Head extends StatelessWidget {
  const _Head(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final p = _paletteOf(context);
    return Row(
      children: [
        CloudyPressable(
          onPressed: () => Navigator.maybePop(context),
          semanticLabel: 'Back',
          child: SizedBox.square(
            dimension: CloudyControls.hit,
            child: Center(
              child: IconTheme(
                data: IconThemeData(color: p.text3, size: CloudyControls.glyph),
                child: const CloudyIcon(CloudyIcons.arrowLeft),
              ),
            ),
          ),
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CloudyType.name.copyWith(color: p.text),
            ),
          ),
        ),
      ],
    );
  }
}

/// Whether something answers: a filled stone, or an empty one.
class _Stone extends StatelessWidget {
  const _Stone({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final p = _paletteOf(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: on ? p.success : null,
        shape: CircleBorder(
          side: on
              ? BorderSide.none
              : BorderSide(color: p.text4, width: CloudySpace.cut),
        ),
      ),
      child: const SizedBox.square(dimension: CloudyControls.mark / 2),
    );
  }
}

/// The settings: groups under their names. "Changes from this phone" off
/// turns the rest pale.
class ServerSettings extends StatefulWidget {
  /// Constructs the page.
  const ServerSettings({super.key});

  @override
  State<ServerSettings> createState() => _ServerSettingsState();
}

class _ServerSettingsState extends State<ServerSettings> {
  bool _mayChange = true;
  bool _failed = true;
  bool _full = false;
  int _quiet = 1;
  int _summary = 1;
  bool _sent = false;
  int _size = 1;
  double _keep = 30;
  final TextEditingController _name = TextEditingController(text: 'attic');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  // A switch without something to hear it is off.
  ValueChanged<bool>? _when(ValueChanged<bool> change) =>
      _mayChange ? (on) => setState(() => change(on)) : null;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: const _Head('Settings'),
    body: (context, padding) => ListView(
      padding: padding,
      children: _spaced([
        CloudyGroup(
          'Notifications',
          leading: const CloudyIcon(CloudyIcons.bell),
          children: [
            CloudySettingRow(
              label: 'A backup fails',
              description: 'Also when the app is closed',
              value: _failed,
              onChanged: _when((on) => _failed = on),
            ),
            CloudySettingRow(
              label: 'A disk is nearly full',
              value: _full,
              onChanged: _when((on) => _full = on),
            ),
            CloudySettingRow(
              label: 'Quiet hours',
              control: CloudySegmented(
                segments: const ['Off', '22 to 8', '0 to 9'],
                selectedIndex: _quiet,
                onSelected: (i) => setState(() => _quiet = i),
              ),
            ),
            CloudySettingRow(
              label: 'A summary of what changed overnight',
              control: CloudySegmented(
                segments: const ['Off', 'Daily', 'Weekly'],
                selectedIndex: _summary,
                onSelected: (i) => setState(() => _summary = i),
              ),
            ),
            CloudySettingRow(
              label: 'A test to this phone',
              description: _sent
                  ? 'Sent. It arrives within a minute, also when the app is '
                        'closed.'
                  : null,
              control: CloudyButton(
                label: _sent ? 'Send another one' : 'Send',
                onPressed: () => setState(() => _sent = !_sent),
              ),
            ),
          ],
        ),
        CloudyGroup(
          'New backups',
          leading: const CloudyIcon(CloudyIcons.plus),
          children: [
            CloudySettingRow(
              label: 'Pictures',
              control: CloudySegmented(
                segments: const ['Small', 'Large', 'Raw'],
                selectedIndex: _size,
                onSelected: (i) => setState(() => _size = i),
              ),
            ),
            CloudySettingRow(
              label: 'Keep for',
              enabled: _mayChange,
              slider: CloudySlider(
                value: _keep,
                min: 5,
                max: 90,
                step: 5,
                format: (days) => '${days.round()} days',
                onChanged: (days) => setState(() => _keep = days),
              ),
            ),
            CloudySettingRow(
              label: 'Name of the server',
              enabled: _mayChange,
              control: CloudyInput(
                controller: _name,
                enabled: _mayChange,
                semanticLabel: 'Name of the server',
              ),
            ),
          ],
        ),
        CloudyGroup(
          'Devices',
          leading: const CloudyIcon(CloudyIcons.user),
          value: '3',
          children: [
            for (final (name, seen) in const [
              ('kitchen', 'Online'),
              ('laptop', 'Online'),
              ('old phone', 'Last seen 3 weeks ago'),
            ])
              CloudyRow(
                name,
                leading: _Stone(on: seen == 'Online'),
                value: seen,
                opens: true,
                onPressed: () => Navigator.push(
                  context,
                  CloudyPageRoute<void>(builder: (_) => _DevicePage(name)),
                ),
              ),
          ],
        ),
        CloudyGroup(
          'This phone',
          leading: const CloudyIcon(CloudyIcons.lock),
          children: [
            CloudySettingRow(
              label: 'Changes from this phone',
              value: _mayChange,
              onChanged: (on) => setState(() => _mayChange = on),
            ),
            CloudyRow(
              'Disconnect this phone',
              note: 'You need the code from the server to come back',
              danger: true,
              onPressed: () => Navigator.maybePop(context),
            ),
          ],
        ),
      ]),
    ),
  );
}

class _DevicePage extends StatelessWidget {
  const _DevicePage(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: _Head(name),
    body: (context, padding) => ListView(
      padding: padding,
      children: const [
        CloudyBlock(
          children: [
            CloudyRow('Last backup', value: 'Today, 6:12'),
            CloudyRow('Address', value: '192.168.1.24'),
            CloudyRow('Storage', value: '212 GB', note: 'Photos and notes'),
          ],
        ),
      ],
    ),
  );
}

/// The backups: the running one on a card that opens to its reason, and older
/// ones folded away until they are asked for. The app keeps which are open.
class BackupsPage extends StatefulWidget {
  /// Constructs the page.
  const BackupsPage({super.key});

  @override
  State<BackupsPage> createState() => _BackupsPageState();
}

class _BackupsPageState extends State<BackupsPage> {
  bool _why = false;
  bool _older = false;
  bool _again = false;

  @override
  Widget build(BuildContext context) {
    final p = _paletteOf(context);
    return CloudyScreen(
      head: const _Head('Backups'),
      body: (context, padding) => ListView(
        padding: padding,
        children: _spaced([
          CloudyCard(
            tone: CloudyTone.stopped,
            onTap: () => setState(() => _why = !_why),
            semanticLabel: 'photos, the disk is full',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CloudyCardTitle(
                  'photos',
                  note: 'The disk is full',
                  pills: [
                    CloudyTag('failed', variant: CloudyTagVariant.danger),
                  ],
                ),
                CloudyFold(
                  open: _why,
                  child: Padding(
                    padding: const EdgeInsets.only(top: CloudySpace.between),
                    child: Text(
                      '41 of 96 GB were copied before the disk was full. '
                      'What was copied stays.',
                      style: CloudyType.reading.copyWith(color: p.text),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // The button stands on the title's line as long as that has room.
          CloudyCard(
            title: CloudyCardTitle(
              'letters',
              note: _again
                  ? 'Copying'
                  : 'Stopped at 03:12, the second disk did not answer',
            ),
            titleAction: CloudyButton(
              label: _again ? 'Stop' : 'Try again',
              size: CloudyButtonSize.sm,
              onPressed: () => setState(() => _again = !_again),
            ),
            child: Text(
              'The last whole copy is from Tuesday.',
              style: CloudyType.note.copyWith(color: p.text2),
            ),
          ),
          const CloudyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: CloudySpace.part,
              children: [
                CloudyCardTitle(
                  'notes',
                  large: true,
                  pills: [
                    CloudyTag('running', variant: CloudyTagVariant.accent),
                    CloudyTag('2 waiting'),
                  ],
                ),
                CloudyMeter(
                  label: 'Copied',
                  value: 0.62,
                  valueText: '1.1 of 1.8 GB',
                ),
              ],
            ),
          ),
          CloudyGroup(
            'This week',
            leading: const CloudyIcon(CloudyIcons.success),
            children: [
              for (final (name, date, files) in _week)
                CloudyRow(name, note: date, value: files),
              CloudyDisclosure(
                title: 'Skipped, nothing had changed',
                value: '4',
                initiallyOpen: false,
                flush: true,
                child: Column(
                  children: [
                    for (final name in _skipped) CloudyRow(name, value: 'Mon'),
                  ],
                ),
              ),
            ],
          ),
          CloudyDisclosure(
            title: 'Older backups',
            initiallyOpen: _older,
            onChanged: (open) => _older = open,
            flush: true,
            child: Column(
              children: [
                for (final (name, date, files) in _old)
                  CloudyRow(name, note: date, value: files),
              ],
            ),
          ),
          for (final (name, date, files) in _archive)
            CloudyRow(name, note: date, value: files),
        ]),
      ),
    );
  }
}

const List<(String, String, String)> _week = [
  ('documents', 'Today, 3:00', '214 files'),
  ('photos', 'Yesterday, 3:00', '1,804 files'),
  ('music', 'Monday, 3:00', '12 files'),
];

const List<String> _skipped = ['books', 'recipes', 'scans', 'invoices'];

const List<(String, String, String)> _old = [
  ('documents', '14 December', '96 files'),
  ('photos', '13 December', '2,310 files'),
  ('notes', '12 December', '41 files'),
  ('documents', '7 December', '188 files'),
  ('photos', '6 December', '640 files'),
];

final List<(String, String, String)> _archive = [
  for (var week = 48; week > 34; week--)
    ('Week $week', 'Whole server', '${1000 + week * 37} files'),
];

/// The files: three places, and the views of each.
class FilesPage extends StatefulWidget {
  /// Constructs the page.
  const FilesPage({super.key});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  int _place = 0;
  int _view = 0;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: const _Head('Files'),
    body: (context, padding) => ListView(
      padding: padding,
      children: [
        CloudySegmented(
          segments: const ['Photos', 'Documents', 'Bin'],
          selectedIndex: _place,
          onSelected: (i) => setState(() => _place = i),
        ),
        const SizedBox(height: CloudySpace.between),
        CloudyTabs(
          tabs: const [
            CloudyTab('Newest'),
            CloudyTab('Folders', badge: '3'),
            CloudyTab('Shared'),
            CloudyTab('Large files'),
          ],
          selectedIndex: _view,
          onSelected: (i) => setState(() => _view = i),
        ),
        const SizedBox(height: CloudySpace.between),
        CloudyBlock(
          children: [
            for (final name in _files[_view])
              CloudyRow(name, leading: const CloudyIcon(CloudyIcons.file)),
          ],
        ),
      ],
    ),
  );
}

const List<List<String>> _files = [
  ['Snow at the lake.jpg', 'Lantern walk.jpg', 'Cinnamon stars.jpg'],
  ['Christmas', 'New year', 'Mountains'],
  ['Grandma, birthday.jpg'],
  ['Sledging.mp4', 'Concert.mp4'],
];
