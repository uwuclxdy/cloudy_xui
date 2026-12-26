// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The text fields on three small pages: connecting to a computer (labelled
// fields, a code, what is wrong with them), its notes (a search, a box to write
// in that grows and closes, a long note in a list) and the computer itself
// (fields in rows, words not saved yet, words to copy).
//
// PLACEHOLDER(copy): every word on these pages.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The way in: a computer's address and the code it shows.
class ShowFields extends StatefulWidget {
  /// Constructs the page.
  const ShowFields({super.key});

  @override
  State<ShowFields> createState() => _ShowFieldsState();
}

class _ShowFieldsState extends State<ShowFields> {
  final TextEditingController _address = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final FocusNode _codeFocus = FocusNode();
  String? _wrongAddress;
  String? _wrongCode;
  bool _connecting = false;
  bool _connected = false;

  @override
  void dispose() {
    _address.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final address = _address.text.trim();
    setState(() {
      _wrongAddress = RegExp(r'^[\w.-]+:\d+$').hasMatch(address)
          ? null
          : 'Enter a name and a port, like desk.example.net:8443.';
      _wrongCode = _code.text.length == 8 ? null : 'Enter all 8 characters.';
    });
    if (_wrongAddress != null || _wrongCode != null) return;
    setState(() => _connecting = true);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() {
      _connecting = false;
      if (_code.text.startsWith('0')) {
        _wrongCode = 'This code has run out. Make a new one on the computer.';
      }
    });
    if (_wrongCode != null) return;
    setState(() => _connected = true);
    // The check is seen before the next page comes over it.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    await Navigator.push(
      context,
      CloudyPageRoute<void>(builder: (_) => NotesPage(address: address)),
    );
    if (mounted) setState(() => _connected = false);
  }

  // A code is one word in capitals; the dash is only how it is written.
  static String? _codeLetter(String char) {
    if (char == '-' || char == ' ') return '';
    return RegExp('[a-zA-Z0-9]').hasMatch(char) ? char.toUpperCase() : null;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyScreen(
      head: const _Head('Type the code'),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          Padding(
            padding: const EdgeInsets.all(CloudySpace.inset),
            child: Text(
              'The computer shows both under its QR code.',
              style: CloudyType.reading.copyWith(color: p.text3),
            ),
          ),
          CloudyBlock(
            children: [
              CloudyBlockRow(
                padding: const EdgeInsets.all(CloudySpace.nested),
                child: CloudyField(
                  label: 'Address',
                  error: _wrongAddress,
                  child: CloudyInput(
                    controller: _address,
                    placeholder: 'desk.example.net:8443',
                    invalid: _wrongAddress != null,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_wrongAddress == null) return;
                      setState(() => _wrongAddress = null);
                    },
                    onSubmitted: (_) => _codeFocus.requestFocus(),
                  ),
                ),
              ),
              CloudyBlockRow(
                padding: const EdgeInsets.all(CloudySpace.inset),
                child: CloudyField(
                  label: 'Code',
                  child: CloudyCodeField(
                    controller: _code,
                    focusNode: _codeFocus,
                    length: 8,
                    groups: const [4, 4],
                    normalize: _codeLetter,
                    semanticLabel: 'Code',
                    errorText: _wrongCode,
                    busy: _connecting,
                    accepted: _connected,
                    onChanged: (_) {
                      if (_wrongCode == null) return;
                      setState(() => _wrongCode = null);
                    },
                    onCompleted: (_) => unawaited(_connect()),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          CloudyButton(
            label: 'Connect',
            loading: _connecting,
            onPressed: _connect,
          ),
        ],
      ),
    );
  }
}

/// The notes of a computer, a search over them and a box for a new one.
class NotesPage extends StatefulWidget {
  /// Constructs the page.
  const NotesPage({required this.address, super.key});

  /// The computer.
  final String address;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final TextEditingController _draft = TextEditingController();
  final FocusNode _writing = FocusNode();
  String _search = '';
  final List<String> _notes = [
    'Water the plants on Friday',
    'The spare key is with Ada',
    'Ask about the train to Graz',
    'Return the drill',
    'Paint for the shelf, the light grey',
    'Call the dentist after nine',
    'Books to give back: two of the blue ones and the atlas',
    'Pasta, rice, tomatoes, basil',
    'The password hint is the old street',
    'Repair the bike lamp',
    'Birthday on the 14th, a cake with cherries',
    'Print the tickets',
    'Measure the window in the hall',
    'New batteries for the scale',
  ];

  @override
  void dispose() {
    _draft.dispose();
    _writing.dispose();
    super.dispose();
  }

  void _add() {
    final note = _draft.text.trim();
    if (note.isEmpty) return;
    setState(() => _notes.insert(0, note));
    _draft.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final found = [
      for (final note in _notes)
        if (note.toLowerCase().contains(_search)) note,
    ];
    return CloudyScreen(
      head: _Head(
        'Notes',
        end: _HeadButton(
          label: 'This computer',
          icon: CloudyIcons.settings,
          onPressed: () => Navigator.push(
            context,
            CloudyPageRoute<void>(
              builder: (_) => ComputerPage(address: widget.address),
            ),
          ),
        ),
      ),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          CloudySearchField(
            placeholder: 'Search notes',
            onChanged: (words) =>
                setState(() => _search = words.trim().toLowerCase()),
          ),
          const SizedBox(height: CloudySpace.between),
          if (found.isEmpty)
            Padding(
              padding: const EdgeInsets.all(CloudySpace.inset),
              child: Text(
                'No note found.',
                style: CloudyType.reading.copyWith(color: p.text3),
              ),
            )
          else
            for (final note in found)
              CloudyBlockRow.pressable(
                key: ValueKey(note),
                id: note,
                semanticLabel: note,
                onPressed: () => Navigator.push(
                  context,
                  CloudyPageRoute<void>(
                    from: note,
                    builder: (_) => NotePage(note: note),
                  ),
                ),
                child: Text(
                  note,
                  style: CloudyType.row.copyWith(color: p.text),
                ),
              ),
        ],
      ),
      foot: CloudyBlock(
        children: [
          CloudyBlockRow(
            minHeight: CloudyControls.head,
            padding: const EdgeInsetsDirectional.fromSTEB(
              CloudySpace.inset,
              CloudySpace.nested,
              CloudySpace.nested,
              CloudySpace.nested,
            ),
            // One line while nobody writes, all of it with the keyboard.
            child: ListenableBuilder(
              listenable: _writing,
              builder: (context, _) => CloudyInput(
                controller: _draft,
                focusNode: _writing,
                place: CloudyInputPlace.none,
                variant: CloudyInputVariant.multiline,
                minLines: 1,
                maxLines: _writing.hasFocus ? 8 : 1,
                placeholder: 'New note',
                semanticLabel: 'New note',
                textCapitalization: TextCapitalization.sentences,
                trailing: _HeadButton(
                  label: 'Add the note',
                  icon: CloudyIcons.arrowUp,
                  size: CloudyControls.button,
                  onPressed: _add,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One note: a title and a text as long as it gets, in a list that scrolls.
class NotePage extends StatefulWidget {
  /// Constructs the page.
  const NotePage({required this.note, super.key});

  /// The note's title.
  final String note;

  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  late final TextEditingController _title = TextEditingController(
    text: widget.note,
  );
  final TextEditingController _text = TextEditingController(
    text: 'First look what is there already.\nThen write down what is missing.',
  );
  bool _titled = true;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyScreen(
      head: const _Head('Note'),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          CloudyBlock(
            children: [
              CloudyBlockRow(
                padding: const EdgeInsets.all(CloudySpace.nested),
                child: CloudyField(
                  label: 'Title',
                  error: _titled ? null : 'Enter a title.',
                  child: CloudyInput(
                    controller: _title,
                    invalid: !_titled,
                    onChanged: (words) =>
                        setState(() => _titled = words.trim().isNotEmpty),
                  ),
                ),
              ),
              CloudyBlockRow(
                padding: const EdgeInsets.all(CloudySpace.nested),
                child: CloudyField(
                  label: 'Text',
                  hint: 'It is kept on the computer.',
                  child: CloudyInput(
                    controller: _text,
                    variant: CloudyInputVariant.multiline,
                    minLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          for (var day = 28; day > 8; day--)
            CloudyBlockRow(
              child: Text(
                'Changed on $day November',
                style: CloudyType.note.copyWith(color: p.text4),
              ),
            ),
        ],
      ),
    );
  }
}

/// A computer: its name and its limit, in rows, and its address to copy.
class ComputerPage extends StatefulWidget {
  /// Constructs the page.
  const ComputerPage({required this.address, super.key});

  /// Where it answers.
  final String address;

  @override
  State<ComputerPage> createState() => _ComputerPageState();
}

class _ComputerPageState extends State<ComputerPage> {
  String _savedName = 'desk';
  String _savedLimit = '80';
  late final TextEditingController _name = TextEditingController(
    text: _savedName,
  );
  late final TextEditingController _limit = TextEditingController(
    text: _savedLimit,
  );
  bool _copied = false;
  bool _saved = false;
  Timer? _noted;

  @override
  void dispose() {
    _noted?.cancel();
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  bool get _limitFits => switch (int.tryParse(_limit.text)) {
    final limit? => limit <= 100,
    null => false,
  };

  // A note says what has happened and goes again.
  void _note(VoidCallback says) {
    setState(says);
    _noted?.cancel();
    _noted = Timer(const Duration(milliseconds: 1600), () {
      setState(() => _copied = _saved = false);
    });
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.address));
    if (mounted) _note(() => _copied = true);
  }

  void _save() {
    if (!_limitFits) return setState(() {});
    _note(() {
      _saved = true;
      _savedName = _name.text;
      _savedLimit = _limit.text;
    });
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: const _Head('This computer'),
    body: (context, padding) => ListView(
      padding: padding,
      children: [
        CloudyBlock(
          children: [
            _FieldRow(
              label: 'Name',
              field: CloudyInput(
                controller: _name,
                place: CloudyInputPlace.inRow,
                semanticLabel: 'Name',
                trailing: CloudyUnsaved(controller: _name, saved: _savedName),
              ),
            ),
            _FieldRow(
              label: 'Stop at, in percent',
              note: ListenableBuilder(
                listenable: _limit,
                builder: (context, _) => CloudyFieldNote(
                  error: _limitFits
                      ? null
                      : 'Enter a percentage from 0 to 100.',
                  done: _saved ? 'Saved.' : null,
                ),
              ),
              field: ListenableBuilder(
                listenable: _limit,
                builder: (context, _) => CloudyInput(
                  controller: _limit,
                  place: CloudyInputPlace.inRow,
                  variant: CloudyInputVariant.number,
                  invalid: !_limitFits,
                  semanticLabel: 'Stop at, in percent',
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  trailing: CloudyUnsaved(
                    controller: _limit,
                    saved: _savedLimit,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: CloudySpace.between),
        CloudyButton(label: 'Save', onPressed: _save),
        const SizedBox(height: CloudySpace.speaker),
        CloudyBlock(
          children: [
            CloudyBlockRow(
              padding: const EdgeInsets.all(CloudySpace.nested),
              child: CloudyField(
                label: 'Address',
                done: _copied ? 'Copied.' : null,
                child: CloudyTextBox(widget.address, code: true),
              ),
            ),
            CloudyBlockRow.pressable(
              semanticLabel: 'Copy the address',
              onPressed: _copy,
              child: Text(
                'Copy the address',
                style: CloudyType.row.copyWith(
                  color: CloudyTokens.of(context).palette.text,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// A label with a field at the row's end, or under it where both do not fit.
class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.field, this.note});

  final String label;
  final Widget field;
  final Widget? note;

  @override
  Widget build(BuildContext context) => CloudyBlockRow(
    padding: const EdgeInsetsDirectional.fromSTEB(
      CloudySpace.inset,
      CloudySpace.nested,
      CloudySpace.nested,
      CloudySpace.nested,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: CloudySpace.inset,
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: Text(
                  label,
                  style: CloudyType.row.copyWith(
                    color: CloudyTokens.of(context).palette.text,
                  ),
                ),
              ),
            ),
            Expanded(child: field),
          ],
        ),
        ?note,
      ],
    ),
  );
}

/// The head of a page: back when there is a way, the name, and one button.
class _Head extends StatelessWidget {
  const _Head(this.name, {this.end});

  final String name;
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final back = Navigator.canPop(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: back ? CloudySpace.cell : CloudySpace.text,
        end: CloudySpace.cell,
      ),
      child: Row(
        spacing: CloudySpace.cell,
        children: [
          if (back)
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
                style: CloudyType.name.copyWith(
                  color: CloudyTokens.of(context).palette.text,
                ),
              ),
            ),
          ),
          ?end,
        ],
      ),
    );
  }
}

class _HeadButton extends StatelessWidget {
  const _HeadButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.size = CloudyControls.hit,
  });

  final String label;
  final CloudyIcons icon;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => CloudyPressable(
    onPressed: onPressed,
    semanticLabel: label,
    child: SizedBox.square(
      dimension: size,
      child: Center(child: CloudyIcon(icon)),
    ),
  );
}
