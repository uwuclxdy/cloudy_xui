// The settings: they come in from the side, on blocks of cut rows. Every
// control keeps the ink tone; nothing here wears the accent.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/phone_data.dart';
import 'package:cloudy_xui_example/phone_parts.dart';
import 'package:material_ui/material_ui.dart';

/// The settings page.
class SettingsPage extends StatefulWidget {
  /// Constructs the page.
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _needsYou = true;
  bool _isDone = false;
  int _quiet = 1;
  int _model = 0;
  double _stopAt = 0.8;
  final TextEditingController _name = TextEditingController(text: 'My phone');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _disconnect() => showCloudyAlert<void>(
    context: context,
    title: 'Disconnect this phone?',
    message:
        'Your sessions keep running on your computers. To come back you scan '
        'the code again.',
    actions: const [
      CloudyAlertAction(
        label: 'Cancel',
        value: null,
        role: CloudyAlertRole.cancel,
      ),
      CloudyAlertAction(
        label: 'Disconnect',
        value: null,
        role: CloudyAlertRole.destructive,
      ),
    ],
  );

  static String _limit(double share) =>
      '${(share * 100).round()}% of the weekly limit';

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CloudyScreen(
      head: const PageHead('Settings'),
      body: (context, padding) => ListView(
        padding: padding + const EdgeInsets.only(top: 10),
        children: [
          SettingsGroup(
            'Notifications',
            children: [
              _SwitchRow(
                label: 'A session needs you',
                note: 'Also when the app is closed',
                on: _needsYou,
                onChanged: (on) => setState(() => _needsYou = on),
              ),
              _SwitchRow(
                label: 'A session is done',
                on: _isDone,
                onChanged: (on) => setState(() => _isDone = on),
              ),
              _ControlRow(
                label: 'Quiet hours',
                control: WordPick(
                  words: const ['Off', '22 to 8', '0 to 9'],
                  picked: _quiet,
                  onPicked: (i) => setState(() => _quiet = i),
                ),
              ),
            ],
          ),
          SettingsGroup(
            'New sessions',
            children: [
              _ControlRow(
                label: 'Model',
                control: WordPick(
                  words: const ['Opus', 'Sonnet', 'Haiku'],
                  picked: _model,
                  onPicked: (i) => setState(() => _model = i),
                ),
              ),
              CloudyPart(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 13, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExcludeSemantics(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: CloudySpace.inset,
                        children: [
                          Text(
                            'Stop at',
                            style: CloudyType.row.copyWith(color: p.text),
                          ),
                          Text(
                            _limit(_stopAt),
                            style: CloudyType.note.copyWith(
                              color: p.text4,
                              fontFeatures: CloudyType.tnum,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ShareSlider(
                      value: _stopAt,
                      steps: 20,
                      label: 'Stop at',
                      spoken: _limit,
                      onChanged: (v) => setState(() => _stopAt = v),
                    ),
                  ],
                ),
              ),
              _ControlRow(
                label: 'Name for this phone',
                control: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.track,
                    borderRadius: CloudyRadii.pillAll,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: CloudyControls.inRow,
                      maxWidth: MediaQuery.textScalerOf(context).scale(152),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: BareField(
                        controller: _name,
                        label: 'Name for this phone',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SettingsGroup(
            'Computers',
            children: [
              for (final computer in computers) _ComputerRow(computer),
            ],
          ),
          SettingsGroup(
            'This phone',
            children: [
              CloudyPart.pressable(
                onPressed: _disconnect,
                semanticLabel:
                    'Disconnect this phone, You need the code from a computer '
                    'to come back',
                minHeight: CloudyControls.rowNoted,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Disconnect this phone',
                      style: CloudyType.row.copyWith(color: p.dangerText),
                    ),
                    Text(
                      'You need the code from a computer to come back',
                      style: CloudyType.note.copyWith(color: p.text4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The head of a page that came from the side: back, and the page's name.
class PageHead extends StatelessWidget {
  /// Constructs the head.
  const PageHead(this.name, {super.key});

  /// The page's name.
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4, end: CloudySpace.text),
    child: Row(
      spacing: 4,
      children: [
        IconPress(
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
              style: CloudyType.name.copyWith(color: paletteOf(context).text),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A heading over one block of rows.
class SettingsGroup extends StatelessWidget {
  /// Constructs the group.
  const SettingsGroup(this.name, {required this.children, super.key});

  /// The heading.
  final String name;

  /// The rows.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
          child: Semantics(
            header: true,
            child: Text(
              name,
              style: CloudyType.group.copyWith(color: paletteOf(context).text3),
            ),
          ),
        ),
        CloudyBlock(children: children),
      ],
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.on,
    required this.onChanged,
    this.note,
  });

  final String label;
  final String? note;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CloudyPart.pressable(
      onPressed: () => onChanged(!on),
      semanticLabel: note == null ? label : '$label, $note',
      toggled: on,
      minHeight: note == null ? CloudyControls.row : CloudyControls.rowNoted,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 14, 8),
      child: Row(
        spacing: CloudySpace.inset,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: CloudyType.row.copyWith(color: p.text)),
                if (note case final note?)
                  Text(note, style: CloudyType.note.copyWith(color: p.text4)),
              ],
            ),
          ),
          SwitchLook(on: on),
        ],
      ),
    );
  }
}

/// A label with a control at the row's end, or under it where both do not fit.
class _ControlRow extends StatelessWidget {
  const _ControlRow({required this.label, required this.control});

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => CloudyPart(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 6, 6),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CloudySpace.inset,
        runSpacing: 6,
        children: [
          ExcludeSemantics(
            child: Text(
              label,
              style: CloudyType.row.copyWith(color: paletteOf(context).text),
            ),
          ),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: label,
            child: control,
          ),
        ],
      ),
    ),
  );
}

class _ComputerRow extends StatelessWidget {
  const _ComputerRow(this.computer);

  final Computer computer;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CloudyPart.pressable(
      onPressed: () => Navigator.push(
        context,
        CloudyPageRoute<void>(builder: (_) => _ComputerPage(computer)),
      ),
      semanticLabel: '${computer.name}, ${computer.seen}',
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 1, end: 13),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: computer.online ? p.success : null,
                border: computer.online
                    ? null
                    : Border.all(color: p.text4, width: 2),
                borderRadius: BorderRadius.circular(computer.online ? 3 : 4),
              ),
              child: const SizedBox.square(dimension: 10),
            ),
          ),
          Expanded(
            child: Text(
              computer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CloudyType.row.copyWith(color: p.text),
            ),
          ),
          Text(
            computer.seen,
            maxLines: 1,
            style: CloudyType.note.copyWith(color: p.text4),
          ),
          const SizedBox(width: 8),
          IconTheme(
            data: IconThemeData(color: p.text4, size: 12),
            child: const CloudyIcon(CloudyIcons.chevronRight),
          ),
        ],
      ),
    );
  }
}

class _ComputerPage extends StatelessWidget {
  const _ComputerPage(this.computer);

  final Computer computer;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: PageHead(computer.name),
    body: (context, padding) => ListView(
      padding: padding,
      children: [
        CloudyBlock(
          children: [
            CloudyPart(
              child: Text(
                computer.seen,
                style: CloudyType.row.copyWith(color: paletteOf(context).text),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
