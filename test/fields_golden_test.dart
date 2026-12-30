// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The text fields side by side: on the page and in a block, with a value, a
// hint, a draft that is not saved, more lines than they show and something
// wrong; words to copy; and the boxes of a code.
//
// ignore_for_file: discarded_futures, unnecessary_type_name_in_constructor
// goldenTest registers tests; awaiting each would deadlock the runner. The
// constructor keeps the spelling the rest of the package has.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Fields extends StatefulWidget {
  const _Fields();

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  final TextEditingController _search = TextEditingController(text: 'drill');
  final TextEditingController _name = TextEditingController(text: 'My phone');
  final TextEditingController _address = TextEditingController(text: 'desk');
  final TextEditingController _limit = TextEditingController(text: '95');
  final TextEditingController _note = TextEditingController(
    text: 'one\ntwo\nthree\nfour\nfive',
  );
  final TextEditingController _code = TextEditingController(text: 'K7M');

  @override
  void dispose() {
    for (final words in [_search, _name, _address, _limit, _note, _code]) {
      words.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.between,
      children: [
        CloudySearchField(controller: _search),
        CloudyBlock(
          children: [
            for (final field in <Widget>[
              CloudyInput(
                label: 'Name',
                hint: 'Others see it.',
                controller: _name,
              ),
              const CloudyInput(
                placeholder: 'Nickname',
                semanticLabel: 'Nickname',
              ),
              CloudyInput(
                controller: _name,
                enabled: false,
                semanticLabel: 'My phone',
              ),
              CloudyInput(
                label: 'Address',
                error: 'Enter a name and a port.',
                controller: _address,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SizedBox(
                  width: 140,
                  child: CloudyInput(
                    controller: _limit,
                    semanticLabel: 'Limit',
                    place: CloudyInputPlace.inRow,
                    variant: CloudyInputVariant.number,
                    trailing: CloudyUnsaved(controller: _limit, saved: '80'),
                  ),
                ),
              ),
              CloudyInput(
                controller: _note,
                semanticLabel: 'Note',
                variant: CloudyInputVariant.multiline,
                minLines: 1,
                maxLines: 3,
              ),
              const CloudyField(
                label: 'Unsent',
                done: 'Copied.',
                child: CloudyTextBox('Rename the file as well'),
              ),
              CloudyField(
                label: 'Code',
                child: CloudyCodeField(
                  controller: _code,
                  length: 6,
                  groups: const [3, 3],
                  semanticLabel: 'Code',
                ),
              ),
              CloudyCodeField(
                controller: _code,
                length: 6,
                groups: const [3, 3],
                semanticLabel: 'Code',
                errorText: 'This code has run out.',
              ),
            ])
              CloudyBlockRow(
                padding: const EdgeInsets.all(CloudySpace.inset),
                child: field,
              ),
          ],
        ),
      ],
    ),
  );
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (label, scaler) in cloudyGoldenScales) {
      goldenTest(
        'fields ${brightness.name} $label',
        fileName: 'fields_${brightness.name}_$label',
        builder: () => cloudyScenario(
          name: 'fields',
          brightness: brightness,
          textScaler: scaler,
          singleGround: true,
          childBuilder: _Fields.new,
        ),
      );
    }
  }
}
