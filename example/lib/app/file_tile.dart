// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A file, in the box and on a message, and the button that adds one.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/shot.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:cloudy_xui_example/app/uploads.dart';
import 'package:material_ui/material_ui.dart';

/// The tile of [file]. The same file flies from the box to its message.
class FileTile extends StatelessWidget {
  /// Constructs the tile.
  const FileTile(this.file, {super.key, this.uploads, this.off});

  /// The file.
  final Upload file;

  /// The box it lies in; null on a message.
  final Uploads? uploads;

  /// Why the box takes no file, in a word or two; null for one that does.
  final String? off;

  @override
  Widget build(BuildContext context) {
    final uploads = this.uploads;
    return CloudyFlightPlace(
      id: file,
      child: CloudyAttachmentTile(
        name: file.name,
        note: file.size,
        picture: switch (file.picture) {
          final picture? => Shot(picture),
          null => null,
        },
        reason: off ?? (file.tooLarge ? 'Too large' : null),
        state: off == null ? file.state : CloudyAttachmentState.refused,
        share: file.share,
        onRemove: uploads == null ? null : () => uploads.remove(file),
        onRetry: uploads == null ? null : () => uploads.load(file),
      ),
    );
  }
}

/// The plus of a box, and the menu that grows out of it.
class AddFileButton extends StatelessWidget {
  /// Constructs the button; [why] says why no file can be added here.
  const AddFileButton({super.key, this.uploads, this.why, this.onWhy});

  /// The files of the box; null where it takes none.
  final Uploads? uploads;

  /// Why it takes none.
  final String? why;

  /// Runs with [why] on a press.
  final ValueChanged<String>? onWhy;

  static const String _id = 'add a file';

  void _pick(BuildContext context, {required bool photo}) {
    Navigator.pop(context);
    final uploads = this.uploads!;
    uploads.add(pickedFile(photo: photo, at: uploads.files.length));
  }

  @override
  Widget build(BuildContext context) => CloudyUnavailable(
    why: why,
    onWhy: (why) => onWhy?.call(why),
    child: CloudyButton(
      // The same one in every build: the menu goes back into it, and a file
      // that joins the box builds the box anew.
      id: _id,
      icon: CloudyIcons.plus,
      semanticLabel: 'Add',
      variant: CloudyButtonVariant.secondary,
      onPressed: () => unawaited(
        Navigator.push(
          context,
          CloudyPanelRoute<void>(
            from: _id,
            semanticLabel: 'Add',
            builder: (context) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyRow(
                  'Photos',
                  leading: const CloudyIcon(CloudyIcons.photo),
                  onPressed: () => _pick(context, photo: true),
                ),
                CloudyRow(
                  'Files',
                  leading: const CloudyIcon(CloudyIcons.file),
                  onPressed: () => _pick(context, photo: false),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
