// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's overlays page: every surface that opens on demand, each
// from the action that would open it in an app. A dialog to pick a folder, an
// alert that destroys and one whose answer takes a while and fails once, a
// share sheet, toasts in three tones, a view menu with checkbox rows and a
// build popover. The page holds no text input or inner scroll,
// so the page column is its one scrollable.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The key of the trigger that opens [surface]: toast, modal, alert, sheet.
ValueKey<(String, String)> _show(String surface) =>
    ValueKey(('galleryShow', surface));

const List<(String, String)> _people = [
  ('Mia Chen', 'Platform lead'),
  ('Jonas Weber', 'Backend'),
  ('Priya Raman', 'Site reliability'),
  ('Tomás Ortega', 'Frontend'),
  ('Aiko Tanaka', 'Design'),
  ('Lena Fischer', 'Support'),
];

/// The overlays page.
class SurfacesPage extends StatefulWidget {
  /// Constructs the page.
  const SurfacesPage({super.key});

  @override
  State<SurfacesPage> createState() => _SurfacesPageState();
}

class _SurfacesPageState extends State<SurfacesPage> {
  String _last = 'Nothing yet';
  bool _menu = false;
  bool _showPaused = true;
  bool _groupByRegion = false;
  final CloudyPopoverController _popover = CloudyPopoverController();
  final LayerLink _popoverLink = LayerLink();
  final Object _popoverGroup = Object();

  void _heard(String what) => setState(() => _last = what);

  // PLACEHOLDER(copy): the words of the dialogs are invented.
  Future<void> _move() async {
    final picked = await showCloudyModal<String>(
      context: context,
      builder: (context) => CloudyModal(
        head: const Text('Move to'),
        nested: true,
        body: CloudyBlock(
          children: [
            for (final folder in const ['Pricing', 'Launch', 'Archive'])
              CloudyBlockRow.pressable(
                semanticLabel: folder,
                onPressed: () => Navigator.pop(context, folder),
                child: Text(folder),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    _heard(picked == null ? 'Left where it was' : 'Moved to $picked');
  }

  // The first try does not go through.
  bool _reached = false;

  Future<String?> _publishing() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    final reached = _reached;
    _reached = true;
    return reached ? null : 'cdn.example.com is unreachable.';
  }

  Future<void> _publish() async {
    final published = await showCloudyAlert<bool>(
      context: context,
      title: 'Publish the page?',
      message: 'Everyone with the link sees it at once.',
      actions: [
        CloudyAlertAction(
          label: 'Publish',
          value: true,
          preferred: true,
          work: _publishing,
        ),
        const CloudyAlertAction(
          label: 'Cancel',
          value: false,
          role: CloudyAlertRole.cancel,
        ),
      ],
    );
    if (!mounted) return;
    _heard(published == true ? 'Page published' : 'Not published');
  }

  Future<void> _delete() async {
    final picked = await showCloudyAlert<String>(
      context: context,
      title: 'Delete project?',
      message: 'Its 12 services and their logs go too.',
      actions: const [
        CloudyAlertAction(
          label: 'Cancel',
          value: 'cancel',
          role: CloudyAlertRole.cancel,
        ),
        CloudyAlertAction(
          label: 'Delete',
          value: 'delete',
          role: CloudyAlertRole.destructive,
          icon: CloudyIcons.trash,
        ),
      ],
    );
    if (!mounted) return;
    _heard(picked == 'delete' ? 'Project deleted' : 'Kept the project');
  }

  Future<void> _share() async {
    final picked = await showCloudySheet<String>(
      context: context,
      builder: (context, controller) => _ShareSheet(
        key: const ValueKey('gallerySheetBody'),
        controller: controller,
      ),
    );
    if (!mounted) return;
    _heard(picked == null ? 'Sheet closed' : 'Shared with $picked');
  }

  // PLACEHOLDER(copy): the words of the toasts are invented.
  // What runs turns into its result in place: both have the same id.
  Future<void> _deploy() async {
    CloudyToast.show(
      context,
      id: 'deploy',
      title: 'Deploying checkout',
      running: true,
      stays: true,
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    CloudyToast.show(
      context,
      id: 'deploy',
      title: 'Deploy complete',
      variant: CloudyToastVariant.success,
    );
  }

  void _archive() => CloudyToast.show(
    context,
    title: 'Project archived',
    icon: const CloudyIcon(CloudyIcons.folder),
    action: CloudyToastAction(
      label: 'Undo',
      onPressed: () => _heard('Project brought back'),
    ),
  );

  void _quota() => CloudyToast.show(
    context,
    title: 'Build minutes at 90%',
    message: 'New builds queue once the cycle runs out.',
    variant: CloudyToastVariant.warning,
  );

  void _test() => CloudyToast.show(
    context,
    title: 'Build 4813 failed. 3 tests failed in ledger.',
    variant: CloudyToastVariant.danger,
    action: CloudyToastAction(label: 'Try again', onPressed: _test),
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return GalleryPage(
      title: 'Overlays',
      subtitle: 'Last: $_last',
      children: [
        GallerySection(
          title: 'Dialogs',
          children: [
            CloudyCard(
              title: const CloudyCardTitle(
                'Q4 pricing page',
                note: 'Draft · edited 3 minutes ago',
              ),
              actions: [
                CloudyButton(
                  key: _show('modal'),
                  label: 'Move',
                  onPressed: _move,
                ),
                CloudyButton(label: 'Publish', onPressed: _publish),
                CloudyButton(
                  key: _show('alert'),
                  label: 'Delete project',
                  variant: CloudyButtonVariant.danger,
                  onPressed: _delete,
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Sheet',
          children: [
            Row(
              spacing: CloudySpace.s3,
              children: [
                Expanded(
                  child: Text(
                    'Hand the deploy link to people on the project.',
                    style: CloudyType.base.copyWith(color: p.text2),
                  ),
                ),
                CloudyButton(
                  key: _show('sheet'),
                  label: 'Share',
                  icon: CloudyIcons.upload,
                  onPressed: _share,
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Toasts',
          children: [
            Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s2,
              children: [
                CloudyButton(
                  key: _show('toast'),
                  label: 'Deploy',
                  variant: CloudyButtonVariant.fill,
                  onPressed: _deploy,
                ),
                CloudyButton(
                  label: 'Archive',
                  variant: CloudyButtonVariant.secondary,
                  onPressed: _archive,
                ),
                CloudyButton(
                  label: 'Check quota',
                  variant: CloudyButtonVariant.secondary,
                  onPressed: _quota,
                ),
                CloudyButton(
                  label: 'Run tests',
                  variant: CloudyButtonVariant.secondary,
                  onPressed: _test,
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Menus and popovers',
          children: [
            Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CloudyMenu(
                  open: _menu,
                  onOpenChanged: (open) => setState(() => _menu = open),
                  semanticLabel: 'View options',
                  anchor: CloudyButton(
                    label: 'View',
                    icon: CloudyIcons.filter,
                    variant: CloudyButtonVariant.secondary,
                    onPressed: () => setState(() => _menu = !_menu),
                  ),
                  items: [
                    CloudyMenuItem(
                      label: 'Show paused services',
                      checked: _showPaused,
                      onToggled: (v) => setState(() => _showPaused = v),
                    ),
                    CloudyMenuItem(
                      label: 'Group by region',
                      checked: _groupByRegion,
                      onToggled: (v) => setState(() => _groupByRegion = v),
                    ),
                    const CloudyMenuDivider(),
                    CloudyMenuItem(
                      label: 'Export CSV',
                      icon: CloudyIcons.download,
                      onPressed: () => _heard('Exported 12 services'),
                    ),
                    CloudyMenuItem(
                      label: 'Delete view',
                      danger: true,
                      onPressed: () => _heard('View deleted'),
                    ),
                  ],
                ),
                TapRegion(
                  groupId: _popoverGroup,
                  child: CompositedTransformTarget(
                    link: _popoverLink,
                    child: OverlayPortal(
                      controller: _popover,
                      overlayChildBuilder: (context) => _BuildPopover(
                        link: _popoverLink,
                        group: _popoverGroup,
                        onDismiss: () => setState(_popover.hide),
                      ),
                      child: CloudyButton(
                        label: 'Build 4812',
                        variant: CloudyButtonVariant.secondary,
                        onPressed: () => setState(_popover.toggle),
                      ),
                    ),
                  ),
                ),
                CloudyButton(
                  icon: CloudyIcons.copy,
                  semanticLabel: 'Copy link',
                  variant: CloudyButtonVariant.secondary,
                  onPressed: () {
                    Clipboard.setData(
                      const ClipboardData(
                        text: 'https://deploy.acme.dev/checkout/4812',
                      ),
                    );
                    _heard('Link copied');
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// The build popover hung 4px under its trigger, closed by a tap outside
/// it and its trigger.
class _BuildPopover extends StatelessWidget {
  const _BuildPopover({
    required this.link,
    required this.group,
    required this.onDismiss,
  });

  final LayerLink link;
  final Object group;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Positioned(
      width: 280,
      child: CompositedTransformFollower(
        link: link,
        targetAnchor: Alignment.bottomLeft,
        offset: const Offset(0, CloudySpace.s1),
        child: TapRegion(
          groupId: group,
          onTapOutside: (_) => onDismiss(),
          child: CloudyPopover(
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.s4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s2,
                children: [
                  Text(
                    'Build 4812',
                    style: CloudyType.base.copyWith(
                      fontWeight: CloudyType.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    'Deployed to production 4 minutes ago from main.',
                    style: CloudyType.sm.copyWith(color: p.text2),
                  ),
                  const Wrap(
                    spacing: CloudySpace.s2,
                    children: [
                      CloudyTag('passed', variant: CloudyTagVariant.success),
                      CloudyTag('3 min 41 s'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The share sheet: who gets the link, a row each, in the sheet's own
/// scroll.
class _ShareSheet extends StatelessWidget {
  const _ShareSheet({required this.controller, super.key});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.symmetric(horizontal: CloudySpace.s5),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: CloudySpace.s3),
          child: Text(
            'Share deployment',
            style: CloudyType.md.copyWith(
              fontWeight: CloudyType.w600,
              color: p.text,
            ),
          ),
        ),
        for (final (name, role) in _people) ...[
          CloudyCard(
            semanticLabel: 'Share with $name',
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.s3,
              vertical: CloudySpace.s2,
            ),
            onTap: () => Navigator.pop(context, name),
            child: Row(
              spacing: CloudySpace.s3,
              children: [
                CloudyAvatar(
                  label: galleryInitials(name),
                  semanticLabel: name,
                  size: CloudyAvatarSize.sm,
                ),
                Expanded(
                  child: Text(
                    name,
                    style: CloudyType.base.copyWith(color: p.text),
                  ),
                ),
                Text(role, style: CloudyType.sm.copyWith(color: p.text3)),
              ],
            ),
          ),
          const SizedBox(height: CloudySpace.s2),
        ],
      ],
    );
  }
}
