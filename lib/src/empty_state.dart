// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyEmptyState: nothing there yet, the first start, or something to know
// before going on: a drawing, one line, one sentence and at most two buttons.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// A page or a section that has nothing to list and says why.
///
/// ```dart
/// CloudyEmptyState(
///   icon: CloudyIcons.folder,
///   title: 'No deploys yet',
///   lede: 'Push a branch to see one here.',
///   action: CloudyButton(label: 'Deploy now', onPressed: deploy),
/// )
/// ```
///
/// Another title, sentence, drawing or button is gone over into where it
/// stands.
///
/// It is as high as what it says: put it in a `Center` for a whole page, or
/// straight in a section. While something is still read show its placeholder
/// instead, and a `CloudyCallout` where it could not be read.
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

  /// A decorative icon over the title, where the app has no [drawing].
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

  // The icon's side, and the widest the words and the buttons get: lines of a
  // centred text longer than that are hard to find the start of.
  static const double _icon = 32;
  static const double _words = 320;

  static const EdgeInsets _under = EdgeInsets.only(bottom: CloudySpace.speaker);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyEmptyState(:icon, :drawing, :lede, :action, :secondAction) =
        this;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: _words + 2 * CloudySpace.text,
        ),
        child: Padding(
          padding: const EdgeInsets.all(CloudySpace.text),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Slot(
                state: icon ?? (drawing == null ? null : 'drawing'),
                child: drawing != null
                    ? Padding(
                        padding: _under,
                        child: ExcludeSemantics(
                          child: SizedBox.square(
                            dimension: CloudyControls.drawing,
                            child: drawing,
                          ),
                        ),
                      )
                    : icon != null
                    ? Padding(
                        padding: _under,
                        child: IconTheme(
                          data: IconThemeData(color: p.text4, size: _icon),
                          child: CloudyIcon(icon),
                        ),
                      )
                    : null,
              ),
              _Slot(
                state: title,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: CloudyType.name.copyWith(color: p.text),
                ),
              ),
              _Slot(
                state: lede,
                child: lede == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: CloudySpace.point),
                        child: Text(
                          lede,
                          textAlign: TextAlign.center,
                          style: CloudyType.reading.copyWith(color: p.text3),
                        ),
                      ),
              ),
              _Slot(
                state: (action == null, secondAction == null),
                child: action == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(
                          top: CloudySpace.speaker,
                        ),
                        child: secondAction == null
                            ? action
                            : IntrinsicWidth(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: CloudySpace.between,
                                  children: [action, secondAction],
                                ),
                              ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One part of the state, which another one can take the place of: the old one
/// goes, the new one comes, and its room follows.
class _Slot extends StatelessWidget {
  const _Slot({required this.state, required this.child});

  /// What [child] stands for.
  final Object? state;

  /// Null where there is nothing to show.
  final Widget? child;

  @override
  Widget build(BuildContext context) => CloudySwap(
    state: state,
    room: CloudySwapRoom.glides,
    inTurn: true,
    alignment: Alignment.topCenter,
    child: child,
  );
}
