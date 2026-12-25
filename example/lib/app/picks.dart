// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What is picked in a typing box: the app hands over what there is to pick and
// hears the pick, the box does the rest.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/account.dart';
import 'package:cloudy_xui_example/app/content.dart';
import 'package:flutter/foundation.dart';

/// The models, best first.
const List<({String name, String note})> models = [
  (name: 'Opus', note: 'Best for hard work'),
  (name: 'Sonnet', note: 'Fast, good at most things'),
  (name: 'Haiku', note: 'Fastest, for small jobs'),
];

/// Why the model [i] takes no files; null for one that does.
String? noFiles(int i) =>
    models[i].name == 'Haiku' ? 'Haiku takes no files.' : null;

/// What waits for the person.
const List<({String name, String note})> leaves = [
  (name: 'Ask first', note: 'Every change waits for you'),
  (name: 'Allow edits', note: 'Files change, commands wait'),
  (name: 'Allow all', note: 'Nothing waits for you'),
];

/// Picks the model. Its bars say how strong it is, in the closed box too.
CloudyComposerTool modelTool(ValueNotifier<int> model) => CloudyComposerPick(
  name: 'Model',
  value: model.value,
  onChanged: (next) => model.value = next,
  atRest: true,
  options: [
    for (final (i, (:name, :note)) in models.indexed)
      CloudySelectOption(
        value: i,
        label: name,
        note: note,
        leading: CloudyStrength(models.length - i),
      ),
  ],
);

/// Picks what waits. With nothing waiting the shield stays in sight.
CloudyComposerTool leaveTool(ValueNotifier<int> leave) {
  final all = leave.value == leaves.length - 1;
  return CloudyComposerPick(
    name: 'Permissions',
    value: leave.value,
    onChanged: (next) => leave.value = next,
    mark: const CloudyIcon(CloudyIcons.shield),
    bare: true,
    atRest: all,
    tone: all ? CloudyTone.needsYou : CloudyTone.plain,
    options: [
      for (final (i, (:name, :note)) in leaves.indexed)
        CloudySelectOption(value: i, label: name, note: note),
    ],
  );
}

/// Picks the folder a new session works in; [sessions] counts the ones in one.
CloudyComposerTool folderTool(
  ValueNotifier<int> folder, {
  required int Function(String name) sessions,
}) => CloudyComposerPick(
  name: 'Folder',
  value: folder.value,
  onChanged: (next) => folder.value = next,
  options: [
    for (final (i, name) in folders.indexed)
      CloudySelectOption(
        value: i,
        label: name,
        note: switch (sessions(name)) {
          1 => '1 session',
          final count => '$count sessions',
        },
        leading: const CloudyIcon(CloudyIcons.folder),
      ),
  ],
);

/// Picks the account a new session runs on: the one in use until another is
/// picked. Its ring says how much of it is used.
CloudyComposerTool accountTool(
  ValueNotifier<String?> account,
  Accounts accounts,
) => CloudyComposerPick(
  name: 'Account',
  value: account.value ?? accounts.inUse.name,
  onChanged: (next) => account.value = next,
  options: [
    for (final one in accounts.all)
      CloudySelectOption(
        value: one.name,
        label: one.name,
        note: '${(one.used * 100).round()}% used',
        leading: CloudyRing(
          value: one.used,
          size: CloudyRingSize.row,
          variant: one.used > 0.9
              ? CloudyRingVariant.warn
              : CloudyRingVariant.normal,
          semanticLabel: 'Used',
        ),
      ),
  ],
);
