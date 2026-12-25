// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A backup and what can be done with it, the way an app writes it: a sheet with
// pages for what changed, one as high as its entries to pick a place, a dialog
// that asks for a name, a question before the one thing that cannot be undone,
// and messages at the bottom for what runs and what has happened. Each opens
// out of the row that asks for it.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// A file the backup found changed.
@immutable
class ChangedFile {
  /// Constructs the file.
  const ChangedFile(this.path, this.added, this.removed, this.lines);

  /// Where it lies.
  final String path;

  /// Its new lines.
  final int added;

  /// Its lines that went.
  final int removed;

  /// What changed in it, a line each.
  final List<String> lines;

  /// Its name.
  String get name => path.split('/').last;

  /// What changed, in numbers.
  String get counts => '+$added -$removed';
}

// PLACEHOLDER(copy): the files are invented.
/// The files of the last backup.
final List<ChangedFile> changedFiles = [
  for (final (i, name) in const [
    'notes/shopping.md',
    'notes/garden plan.md',
    'letters/landlord.md',
    'recipes/bread.md',
    'recipes/soup for many people on a cold day.md',
    'travel/packing list.md',
    'travel/train times.md',
    'work/minutes.md',
    'work/offer.md',
    'work/invoice 24.md',
    'work/invoice 25.md',
    'work/invoice 26.md',
  ].indexed)
    ChangedFile(name, 3 + i * 2, i, [
      for (var line = 1; line <= 30 + i * 4; line++)
        line % 4 == 0 ? '- old line $line' : '+ new line $line',
    ]),
];

/// The backup's page.
class OverlaysShow extends StatefulWidget {
  /// Constructs the page.
  const OverlaysShow({super.key});

  @override
  State<OverlaysShow> createState() => _OverlaysShowState();
}

class _OverlaysShowState extends State<OverlaysShow> {
  // PLACEHOLDER(copy): every word below is invented.
  static const _places = [
    ('Laptop', 'In this room'),
    ('Server', '1.2 TB free'),
    ('USB disk', 'Not plugged in'),
  ];

  String _name = 'Sunday';
  int _place = 1;
  bool _deleted = false;
  String _note = '';
  VoidCallback? _running;
  Timer? _ends;

  @override
  void dispose() {
    _ends?.cancel();
    _running?.call();
    super.dispose();
  }

  void _openFiles() => unawaited(
    showCloudySheet<void>(
      context: context,
      from: 'files',
      builder: (context, scroll) => FilesInSheet(files: changedFiles),
    ),
  );

  Future<void> _pickPlace() async {
    final picked = await showCloudySheet<int>(
      context: context,
      from: 'place',
      fits: true,
      builder: (context, scroll) => _Places(
        places: _places,
        picked: _place,
        onPicked: (place) => Navigator.pop(context, place),
      ),
    );
    if (picked != null && mounted) setState(() => _place = picked);
  }

  Future<void> _rename() async {
    final name = await showCloudyModal<String>(
      context: context,
      from: 'name',
      builder: (context) => _Rename(name: _name),
    );
    if (name != null && mounted) setState(() => _name = name);
  }

  Future<void> _write() async {
    final note = await showCloudyModal<String>(
      context: context,
      from: 'note',
      barrierDismissible: false,
      builder: (context) => _Note(note: _note),
    );
    if (note != null && mounted) setState(() => _note = note);
  }

  void _backUp() {
    if (_ends?.isActive ?? false) {
      unawaited(_stop());
      return;
    }
    // The same words again wake the message that is there, and the result takes
    // its place.
    _running = CloudyToast.show(
      context,
      id: 'backup',
      title: 'Backing up',
      running: true,
      stays: true,
    );
    setState(() {
      _ends = Timer(const Duration(seconds: 6), () {
        setState(() {});
        CloudyToast.show(
          context,
          id: 'backup',
          title: 'Backed up',
          variant: CloudyToastVariant.success,
        );
      });
    });
  }

  Future<void> _stop() async {
    final stop = await showCloudyAlert<bool>(
      context: context,
      from: 'run',
      title: 'Stop the backup?',
      message: 'What is copied so far stays.',
      actions: const [
        CloudyAlertAction(
          label: 'Stop it',
          value: true,
          role: CloudyAlertRole.destructive,
          icon: CloudyIcons.stop,
        ),
        CloudyAlertAction(
          label: 'Let it run',
          value: false,
          role: CloudyAlertRole.cancel,
        ),
      ],
    );
    if (stop != true || !mounted) return;
    _running?.call();
    setState(() => _ends?.cancel());
  }

  Future<void> _delete() async {
    final delete = await showCloudyAlert<bool>(
      context: context,
      from: 'delete',
      title: 'Delete this backup?',
      message:
          'Its 412 files go too. The files on your computers stay where they '
          'are.',
      actions: [
        CloudyAlertAction(
          label: 'Delete',
          value: true,
          role: CloudyAlertRole.destructive,
          icon: CloudyIcons.trash,
          work: () => Future.delayed(const Duration(milliseconds: 1200)),
        ),
        const CloudyAlertAction(
          label: 'Cancel',
          value: false,
          role: CloudyAlertRole.cancel,
        ),
      ],
    );
    if (delete != true || !mounted) return;
    setState(() => _deleted = true);
    CloudyToast.show(
      context,
      title: 'Backup deleted',
      action: CloudyToastAction(
        label: 'Undo',
        onPressed: () => setState(() => _deleted = false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyScreen(
      head: WayBack(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: CloudySpace.text),
            child: Text(_name, style: CloudyType.name.copyWith(color: p.text)),
          ),
        ),
      ),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          CloudyBlock(
            children: [
              _Row(
                id: 'files',
                label: '${changedFiles.length} files changed',
                note: 'Since Saturday, 21:04',
                onPressed: _openFiles,
              ),
              _Row(
                id: 'place',
                label: 'Kept on',
                value: _places[_place].$1,
                onPressed: _pickPlace,
              ),
              _Row(id: 'name', label: 'Name', value: _name, onPressed: _rename),
              _Row(id: 'note', label: 'Note', value: _note, onPressed: _write),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          CloudyBlock(
            children: [
              _Row(
                id: 'run',
                label: _ends?.isActive ?? false
                    ? 'Stop the backup'
                    : 'Back up now',
                note: 'Also runs every Sunday',
                onPressed: _backUp,
              ),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          CloudyBlock(
            children: [
              for (final day in const ['Saturday', 'Friday', 'Thursday'])
                _Row(id: day, label: day, note: 'Nothing changed'),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          _Fold(
            open: !_deleted,
            child: CloudyBlock(
              children: [
                _Row(
                  id: 'delete',
                  label: 'Delete this backup',
                  note: 'Its files go too',
                  danger: true,
                  onPressed: _delete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Gives [child] its room while it is there, and closes over it when it goes.
class _Fold extends StatelessWidget {
  const _Fold({required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) => CloudyGlideBuilder(
    to: open ? 1 : 0,
    builder: (context, share, child) => share <= 0
        ? const SizedBox.shrink()
        : ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: share,
              child: Opacity(opacity: share.clamp(0.0, 1.0), child: child),
            ),
          ),
    child: child,
  );
}

/// One row of the page: a label, a note under it, a value at its end.
class _Row extends StatelessWidget {
  const _Row({
    required this.id,
    required this.label,
    this.note,
    this.value,
    this.danger = false,
    this.onPressed,
  });

  final String id;
  final String label;
  final String? note;
  final String? value;
  final bool danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final content = Row(
      spacing: CloudySpace.inset,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: CloudyType.row.copyWith(
                  color: danger ? p.dangerText : p.text,
                ),
              ),
              if (note case final note?)
                Text(note, style: CloudyType.note.copyWith(color: p.text2)),
            ],
          ),
        ),
        if (value case final value?)
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: CloudyType.note.copyWith(color: p.text2),
            ),
          ),
      ],
    );
    final height = note == null ? CloudyControls.row : CloudyControls.rowNoted;
    if (onPressed == null) {
      return CloudyBlockRow(minHeight: height, child: content);
    }
    return CloudyBlockRow.pressable(
      id: id,
      minHeight: height,
      onPressed: onPressed,
      semanticLabel: [label, ?note, ?value].join(', '),
      child: content,
    );
  }
}

/// The changed files and, over them, the one that was picked: two pages in one
/// sheet. The app keeps which one is open; the sheet moves between them.
class FilesInSheet extends StatefulWidget {
  /// Constructs the pages.
  const FilesInSheet({required this.files, super.key});

  /// The files.
  final List<ChangedFile> files;

  @override
  State<FilesInSheet> createState() => _FilesInSheetState();
}

class _FilesInSheetState extends State<FilesInSheet> {
  ChangedFile? _open;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final open = _open;
    Widget counts(ChangedFile file) =>
        Text(file.counts, style: CloudyType.codeLines.copyWith(color: p.text2));
    return CloudySheetPages(
      onBack: () => setState(() => _open = null),
      pages: [
        CloudySheetPage(
          id: 'files',
          title: '${widget.files.length} files changed',
          body: (context, scroll) => ListView.builder(
            controller: scroll,
            padding: EdgeInsets.only(
              bottom:
                  MediaQuery.paddingOf(context).bottom + CloudySpace.between,
            ),
            itemCount: widget.files.length,
            itemBuilder: (context, i) {
              final file = widget.files[i];
              return CloudyBlockRow.pressable(
                onPressed: () => setState(() => _open = file),
                semanticLabel: '${file.path}, ${file.counts}',
                child: Row(
                  spacing: CloudySpace.inset,
                  children: [
                    Expanded(
                      child: Text(
                        file.path,
                        overflow: TextOverflow.ellipsis,
                        style: CloudyType.row.copyWith(color: p.text),
                      ),
                    ),
                    counts(file),
                  ],
                ),
              );
            },
          ),
        ),
        if (open != null)
          CloudySheetPage(
            id: open.path,
            title: open.name,
            end: counts(open),
            body: (context, scroll) => ListView.builder(
              controller: scroll,
              padding: EdgeInsets.fromLTRB(
                CloudySpace.inset,
                0,
                CloudySpace.inset,
                MediaQuery.paddingOf(context).bottom + CloudySpace.between,
              ),
              itemCount: open.lines.length,
              itemBuilder: (context, i) => Text(
                open.lines[i],
                style: CloudyType.codeLines.copyWith(color: p.text2),
              ),
            ),
          ),
      ],
    );
  }
}

class _Places extends StatelessWidget {
  const _Places({
    required this.places,
    required this.picked,
    required this.onPicked,
  });

  final List<(String, String)> places;
  final int picked;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CloudySheetHead('Keep it on'),
        for (final (i, (name, note)) in places.indexed)
          CloudyBlockRow.pressable(
            minHeight: CloudyControls.rowNoted,
            onPressed: () => onPicked(i),
            semanticLabel: '$name, $note',
            checked: i == picked,
            inMutuallyExclusiveGroup: true,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: CloudyType.row.copyWith(color: p.text)),
                      Text(
                        note,
                        style: CloudyType.note.copyWith(color: p.text2),
                      ),
                    ],
                  ),
                ),
                if (i == picked) const CloudyIcon(CloudyIcons.check),
              ],
            ),
          ),
        SizedBox(
          height: MediaQuery.paddingOf(context).bottom + CloudySpace.nested,
        ),
      ],
    );
  }
}

class _Rename extends StatefulWidget {
  const _Rename({required this.name});

  final String name;

  @override
  State<_Rename> createState() => _RenameState();
}

class _RenameState extends State<_Rename> {
  late final TextEditingController _name = TextEditingController(
    text: widget.name,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _name.text.trim());

  @override
  Widget build(BuildContext context) => CloudyModal(
    head: const Text('Name of this backup'),
    nested: true,
    body: CloudyInput(
      controller: _name,
      semanticLabel: 'Name',
      autofocus: true,
      onSubmitted: (_) => _save(),
    ),
    actions: [
      CloudyButton(
        label: 'Cancel',
        variant: CloudyButtonVariant.secondary,
        onPressed: () => Navigator.pop(context),
      ),
      CloudyButton(
        label: 'Save',
        variant: CloudyButtonVariant.fill,
        onPressed: _save,
      ),
    ],
  );
}

/// A note that is not lost by a tap beside it: with something new in it, a way
/// out asks first.
class _Note extends StatefulWidget {
  const _Note({required this.note});

  final String note;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  late final TextEditingController _words = TextEditingController(
    text: widget.note,
  );

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    final leaves =
        _words.text == widget.note ||
        await showCloudyAlert<bool>(
              context: context,
              title: 'Discard the note?',
              actions: const [
                CloudyAlertAction(
                  label: 'Discard',
                  value: true,
                  role: CloudyAlertRole.destructive,
                  icon: CloudyIcons.trash,
                ),
                CloudyAlertAction(
                  label: 'Keep writing',
                  value: false,
                  role: CloudyAlertRole.cancel,
                ),
              ],
            ) ==
            true;
    if (leaves && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CloudyModal(
    head: const Text('Note'),
    nested: true,
    body: CloudyInput(
      controller: _words,
      semanticLabel: 'Note',
      autofocus: true,
      minLines: 3,
      maxLines: 6,
    ),
    actions: [
      CloudyButton(
        label: 'Cancel',
        variant: CloudyButtonVariant.secondary,
        onPressed: _leave,
      ),
      CloudyButton(
        label: 'Save',
        variant: CloudyButtonVariant.fill,
        onPressed: () => Navigator.pop(context, _words.text.trim()),
      ),
    ],
  );
}
