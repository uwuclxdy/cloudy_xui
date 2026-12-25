// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's forms page: creating a service. Named fields over text,
// multiline and number inputs, a region select, plan radios, checkboxes,
// settings cards (the instance ceiling and a text field row among them) and
// an advanced disclosure, and a handoff note's chat composer beside its send
// button; Create checks the fields, marks each bad one and sums them up
// in a callout at the top, or confirms with a toast. Below it, a pairing
// code field with switches for its error, busy and accepted states.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:material_ui/material_ui.dart';

const List<CloudySelectOption<String>> _regions = [
  CloudySelectOption(value: 'us-east-1', label: 'US East (Virginia)'),
  CloudySelectOption(value: 'eu-west-1', label: 'EU West (Ireland)'),
  CloudySelectOption(value: 'ap-south-1', label: 'Asia Pacific (Mumbai)'),
  CloudySelectOption(
    value: 'sa-east-1',
    label: 'South America (São Paulo)',
    enabled: false,
  ),
];

const List<CloudySelectOption<String>> _logLevels = [
  CloudySelectOption(value: 'error', label: 'Errors'),
  CloudySelectOption(value: 'info', label: 'Info'),
  CloudySelectOption(value: 'debug', label: 'Debug'),
];

const List<(String, String)> _plans = [
  ('starter', 'Starter, 1 vCPU'),
  ('standard', 'Standard, 2 vCPU'),
  ('performance', 'Performance, 8 vCPU'),
];

final RegExp _serviceName = RegExp(r'^[a-z][a-z0-9-]*$');

final RegExp _crockford = RegExp(r'^[0-9A-HJKMNP-TV-Z]$');

final RegExp _space = RegExp(r'\s');

/// A pairing code character as the code reads it, rune by rune: a `-` rune
/// or a rune whitespace matches is dropped, then any other non-ASCII rune
/// refuses the character, then the rest are case folded, `O` as `0`, `I`
/// and `L` as `1`, then anything outside Crockford's base32 refused; the
/// mapped runes join.
String? _pairChar(String char) {
  final code = StringBuffer();
  for (final rune in char.runes) {
    final raw = String.fromCharCode(rune);
    if (raw == '-' || _space.hasMatch(raw)) continue;
    if (rune > 0x7f) return null;
    final upper = raw.toUpperCase();
    final mapped = switch (upper) {
      'O' => '0',
      'I' || 'L' => '1',
      _ => upper,
    };
    if (!_crockford.hasMatch(mapped)) return null;
    code.write(mapped);
  }
  return code.toString();
}

/// The forms page.
class FormsPage extends StatefulWidget {
  /// Constructs the page.
  const FormsPage({super.key});

  @override
  State<FormsPage> createState() => _FormsPageState();
}

class _FormsPageState extends State<FormsPage> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _repo = TextEditingController();
  final TextEditingController _about = TextEditingController();
  final TextEditingController _instances = TextEditingController(text: '2');
  final TextEditingController _healthPath = TextEditingController(
    text: '/healthz',
  );
  final TextEditingController _note = TextEditingController();
  final TextEditingController _poolPrefix = TextEditingController(
    text: 'checkout',
  );
  String _region = 'eu-west-1';
  String _plan = 'standard';
  String _logLevel = 'info';
  bool _deployOnPush = true;
  bool _notify = false;
  bool _healthChecks = true;
  bool _autoscale = true;
  bool _zeroDowntime = true;
  double _maxInstances = 6;
  bool _pairExpired = false;
  bool _pairing = false;
  bool _paired = false;
  Map<String, String> _errors = const {};
  final GlobalKey _summaryKey = GlobalKey();
  final FocusNode _summaryFocus = FocusNode(skipTraversal: true);

  @override
  void dispose() {
    for (final c in [_name, _repo, _about, _instances, _healthPath, _note]) {
      c.dispose();
    }
    _poolPrefix.dispose();
    _summaryFocus.dispose();
    super.dispose();
  }

  Map<String, String> _check() {
    final name = _name.text.trim();
    final repo = _repo.text.trim();
    final instances = int.tryParse(_instances.text.trim());
    return {
      if (name.isEmpty)
        'name': 'Enter a service name.'
      else if (!_serviceName.hasMatch(name))
        'name': 'Use lowercase letters, digits and dashes.',
      if (!repo.startsWith('git@') && !repo.startsWith('https://'))
        'repo': 'Enter a git URL starting with git@ or https://.',
      if (instances == null || instances < 1 || instances > 20)
        'instances': 'Enter a whole number from 1 to 20.',
    };
  }

  void _create() {
    final errors = _check();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      // The summary takes focus and the scroll follows it, as the web's form
      // summary does on submit, whatever the form's length.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final summary = _summaryKey.currentContext;
        if (!mounted || summary == null) return;
        _summaryFocus.requestFocus();
        Scrollable.ensureVisible(
          summary,
          duration: CloudyMotion.near,
          curve: CloudyMotion.standard,
        );
      });
      return;
    }
    final region = _regions.firstWhere((r) => r.value == _region).label;
    CloudyToast.show(
      context,
      variant: CloudyToastVariant.success,
      title: 'Service created',
      message: '${_name.text.trim()} is building in $region.',
    );
  }

  // The composer's send: a blank note sends nothing, and the field keeps
  // focus for the next one.
  void _sendNote() {
    final note = _note.text.trim();
    if (note.isEmpty) return;
    _note.clear();
    CloudyToast.show(
      context,
      variant: CloudyToastVariant.success,
      title: 'Note sent',
      message: note,
    );
  }

  void _edited(String field) {
    if (!_errors.containsKey(field)) return;
    setState(() => _errors = {..._errors}..remove(field));
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final errors = _errors;
    return GalleryPage(
      title: 'New service',
      subtitle: 'Acme · Production',
      children: [
        if (errors.isNotEmpty)
          Focus(
            key: _summaryKey,
            focusNode: _summaryFocus,
            child: CloudyCallout(
              variant: CloudyCalloutVariant.danger,
              pageNotice: true,
              title: errors.length == 1
                  ? 'Fix 1 field to create the service'
                  : 'Fix ${errors.length} fields to create the service',
              body: errors.values.join(' '),
            ),
          ),
        GallerySection(
          title: 'Service',
          children: [
            CloudyField(
              label: 'Service name',
              hint: 'Lowercase letters, digits and dashes.',
              error: errors['name'],
              child: CloudyInput(
                controller: _name,
                placeholder: 'checkout-api',
                invalid: errors.containsKey('name'),
                onChanged: (_) => _edited('name'),
              ),
            ),
            CloudyField(
              label: 'Repository',
              hint: 'The build clones it from the default branch.',
              error: errors['repo'],
              child: CloudyInput(
                controller: _repo,
                placeholder: 'git@github.com:acme/checkout.git',
                leading: const CloudyIcon(CloudyIcons.code),
                invalid: errors.containsKey('repo'),
                onChanged: (_) => _edited('repo'),
              ),
            ),
            CloudyField(
              label: 'Description',
              hint: 'Shown to whoever is on call.',
              child: CloudyInput(
                controller: _about,
                variant: CloudyInputVariant.multiline,
                placeholder: 'Takes payment and hands the order to fulfilment.',
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'Placement',
          children: [
            CloudyField(
              label: 'Region',
              hint: 'Where its instances and data live.',
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: CloudySelect<String>(
                  value: _region,
                  options: _regions,
                  onChanged: (v) => setState(() => _region = v),
                ),
              ),
            ),
            Text('Plan', style: CloudyType.fieldLabel.copyWith(color: p.text3)),
            for (final (value, label) in _plans)
              CloudyCheckbox(
                variant: CloudyCheckboxVariant.radio,
                value: _plan == value,
                label: label,
                onChanged: (_) => setState(() => _plan = value),
              ),
          ],
        ),
        GallerySection(
          title: 'Scaling',
          children: [
            CloudyField(
              label: 'Instances',
              hint: 'How many run when traffic is quiet.',
              error: errors['instances'],
              child: CloudyInput(
                controller: _instances,
                variant: CloudyInputVariant.number,
                invalid: errors.containsKey('instances'),
                onChanged: (_) => _edited('instances'),
              ),
            ),
            CloudyBlock(
              children: [
                CloudySettingRow(
                  label: 'Most instances in a spike',
                  slider: CloudySlider(
                    value: _maxInstances,
                    min: 1,
                    max: 20,
                    format: (v) => '${v.round()} instances',
                    onChanged: (v) => setState(() => _maxInstances = v),
                  ),
                ),
                CloudySettingRow(
                  label: 'Auto-scale',
                  description:
                      'Add instances when CPU stays above 70% for 5 minutes.',
                  value: _autoscale,
                  onChanged: (v) => setState(() => _autoscale = v),
                ),
                CloudySettingRow(
                  label: 'Zero-downtime deploys',
                  description: 'Start new instances before old ones stop.',
                  value: _zeroDowntime,
                  onChanged: (v) => setState(() => _zeroDowntime = v),
                ),
                CloudySettingRow(
                  label: 'Log level',
                  control: CloudySelect<String>(
                    value: _logLevel,
                    options: _logLevels,
                    semanticLabel: 'Log level',
                    onChanged: (v) => setState(() => _logLevel = v),
                  ),
                ),
                CloudySettingRow(
                  label: 'Pool prefix',
                  description: 'Names the instances this service starts.',
                  control: CloudyInput(
                    controller: _poolPrefix,
                    semanticLabel: 'Pool prefix',
                    placeholder: 'checkout',
                  ),
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Deploys',
          children: [
            CloudyCheckbox(
              value: _deployOnPush,
              label: 'Deploy on push to main',
              onChanged: (v) => setState(() => _deployOnPush = v),
            ),
            CloudyCheckbox(
              value: _notify,
              label: 'Email me on failure',
              onChanged: (v) => setState(() => _notify = v),
            ),
            CloudyBlock(
              children: [
                CloudySettingRow(
                  label: 'Health checks',
                  value: _healthChecks,
                  onChanged: (v) => setState(() => _healthChecks = v),
                ),
              ],
            ),
            CloudyDisclosure(
              title: 'Advanced',
              initiallyOpen: false,
              child: CloudyField(
                label: 'Health check path',
                hint: 'A 200 here marks an instance ready.',
                child: CloudyInput(controller: _healthPath),
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'Handoff',
          children: [
            // The notes already sent: a bounded scroll box wearing the
            // package's scroll-edge fade, as the composer does past its cap.
            SizedBox(
              height: 66,
              child: CloudyScrollFade(
                axis: Axis.vertical,
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    for (final note in const [
                      '14:02 Deploy paused until the cache warms.',
                      '13:40 Rollback finished; checkout-api is on 1.18.2.',
                      '13:05 Canary at 5% is clean.',
                      '12:50 Deploy started from main.',
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: CloudySpace.s1,
                        ),
                        child: Text(
                          note,
                          style: CloudyType.base.copyWith(color: p.text2),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // A chat composer: one row that grows to six lines, Enter sends
            // from an iOS or desktop hardware keyboard, and the button sends
            // on every platform (Android's Enter types a newline).
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: CloudySpace.s2,
              children: [
                Expanded(
                  child: CloudyField(
                    label: 'Note for whoever is on call',
                    child: CloudyInput(
                      controller: _note,
                      variant: CloudyInputVariant.multiline,
                      minLines: 1,
                      maxLines: 6,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      placeholder: 'The deploy is paused until 14:00.',
                      onSubmitted: (_) => _sendNote(),
                    ),
                  ),
                ),
                // A press outside the field drops its focus (a mouse or
                // stylus press on every platform, a touch on a desktop or the
                // web), so the button joins the field's tap region.
                TextFieldTapRegion(
                  child: CloudyButton(
                    label: 'Send',
                    variant: CloudyButtonVariant.secondary,
                    onPressed: _sendNote,
                  ),
                ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: CloudySpace.s2,
          runSpacing: CloudySpace.s2,
          alignment: WrapAlignment.end,
          children: [
            CloudyButton(
              label: 'Cancel',
              variant: CloudyButtonVariant.secondary,
              onPressed: () => Navigator.maybePop(context),
            ),
            CloudyButton(
              label: 'Create service',
              variant: CloudyButtonVariant.fill,
              onPressed: _create,
            ),
          ],
        ),
        GallerySection(
          title: 'Pairing',
          lede: 'Dashes and lowercase are fine.',
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: CloudySpace.s2,
              children: [
                // The field names itself to a screen reader.
                ExcludeSemantics(
                  child: Text(
                    'Pairing code',
                    style: CloudyType.fieldLabel.copyWith(color: p.text3),
                  ),
                ),
                CloudyCodeField(
                  length: 8,
                  groups: const [4, 4],
                  normalize: _pairChar,
                  semanticLabel: 'Pairing code',
                  errorText: _pairExpired
                      ? 'That code expired. Ask the computer for a new one.'
                      : null,
                  busy: _pairing,
                  accepted: _paired,
                ),
              ],
            ),
            CloudyBlock(
              children: [
                CloudySettingRow(
                  label: 'Expired code',
                  value: _pairExpired,
                  onChanged: (v) => setState(() => _pairExpired = v),
                ),
                CloudySettingRow(
                  label: 'Pairing in progress',
                  value: _pairing,
                  onChanged: (v) => setState(() => _pairing = v),
                ),
                CloudySettingRow(
                  label: 'Paired',
                  value: _paired,
                  onChanged: (v) => setState(() => _paired = v),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
