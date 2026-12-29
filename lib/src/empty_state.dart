// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyEmptyState: an explanation where the first row will be, and what to
// do next at the foot.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/icon_tile.dart';
import 'package:cloudy_xui/src/page_room.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// A page or a section that has nothing to list and says why.
///
/// ```dart
/// CloudyScreen(
///   body: (context, padding) => ListView(
///     padding: padding,
///     children: [
///       if (deploys.isEmpty)
///         CloudyEmptyState(
///           icon: CloudyIcons.folder,
///           title: 'No deploys yet',
///           lede: 'Push a branch to see one here.',
///           action: CloudyButton(label: 'Deploy now', onPressed: deploy),
///         ),
///       for (final deploy in deploys) DeployRow(deploy),
///     ],
///   ),
/// )
/// ```
///
/// Alone in the scroll view of a `CloudyScreen`'s body it is as high as the
/// page has room, so its buttons stand at the page's foot until larger text
/// needs more. A `CloudyCallout`, a `CloudyNotices` and an empty box beside it
/// leave them there. With anything else beside it, or in a card or a block, it
/// is as high as its words. While loading show a placeholder instead, and a
/// `CloudyCallout` where the list could not be read.
class CloudyEmptyState extends StatelessWidget {
  /// Constructs a [CloudyEmptyState].
  const CloudyEmptyState({
    required this.title,
    super.key,
    this.icon,
    this.drawing,
    this.lede,
    this.action,
    this.secondAction,
  }) : assert(
         icon == null || drawing == null,
         'CloudyEmptyState: a drawing stands in the place of the icon',
       ),
       assert(
         secondAction == null || action != null,
         'CloudyEmptyState: the second action stands under a first',
       );

  /// The title line.
  final String title;

  /// A decorative icon beside the title, where the app has no [drawing].
  final CloudyIcons? icon;

  /// The app's own drawing over the title, in a place [CloudyControls.drawing]
  /// wide and high. Decorative: a screen reader passes over it.
  final Widget? drawing;

  /// One sentence under the title.
  final String? lede;

  /// What to do now.
  final Widget? action;

  /// The way past it, under [action] and as wide.
  final Widget? secondAction;

  @override
  Widget build(BuildContext context) =>
      CloudyPageRoom(child: _contents(context));

  Widget _contents(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyEmptyState(:icon, :drawing, :lede, :action, :secondAction) =
        this;
    return Padding(
      padding: const EdgeInsets.all(CloudySpace.text),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: CloudyLayout.column),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Slot(
                  state: drawing != null,
                  child: drawing == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(
                            bottom: CloudySpace.inset,
                          ),
                          child: ExcludeSemantics(
                            child: SizedBox.square(
                              dimension: CloudyControls.drawing,
                              child: drawing,
                            ),
                          ),
                        ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Slot(
                      state: icon,
                      child: icon == null
                          ? null
                          : Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: CloudySpace.inset,
                              ),
                              child: CloudyIconTile(icon),
                            ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Slot(
                            state: title,
                            child: Text(
                              title,
                              style: CloudyType.name.copyWith(color: p.text),
                            ),
                          ),
                          _Slot(
                            state: lede,
                            child: lede == null
                                ? null
                                : Text(
                                    lede,
                                    style: CloudyType.reading.copyWith(
                                      color: p.text3,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _Slot(
            alignment: AlignmentDirectional.bottomStart,
            state: (action == null, secondAction == null),
            child: action == null
                ? null
                : ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CloudyLayout.column,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(top: CloudySpace.speaker),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: CloudySpace.between,
                        children: [action, ?secondAction],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.state,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
  });

  final Object? state;
  final Widget? child;
  final AlignmentDirectional alignment;

  @override
  Widget build(BuildContext context) => CloudySwap(
    state: state,
    room: CloudySwapRoom.glides,
    inTurn: true,
    alignment: alignment.resolve(Directionality.of(context)),
    child: child,
  );
}
