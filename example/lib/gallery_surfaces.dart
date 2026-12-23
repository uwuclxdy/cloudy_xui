// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's overlays page: every surface that opens on demand, each
// from the action that would open it in an app. A discard modal and a
// delete alert, a share sheet, toasts in three tones, a view menu with
// checkbox rows, a build popover, a tooltip, and the command palette from
// its button or Cmd/Ctrl+K. The page holds no text input or inner scroll,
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
  bool _palette = false;
  String _query = '';
  final CloudyPopoverController _popover = CloudyPopoverController();
  final LayerLink _popoverLink = LayerLink();
  final Object _popoverGroup = Object();

  void _heard(String what) => setState(() => _last = what);

  Future<void> _discard() async {
    final discard = await showCloudyModal<bool>(
      context: context,
      builder: (context) => CloudyModal(
        head: const Text('Discard this draft?'),
        body: const Text(
          'Your edits to the Q4 pricing page will be lost. This cannot be '
          'undone.',
        ),
        actions: [
          CloudyButton(
            label: 'Keep editing',
            variant: CloudyButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, false),
          ),
          CloudyButton(
            label: 'Discard',
            variant: CloudyButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (!mounted) return;
    _heard(discard == true ? 'Draft discarded' : 'Kept editing');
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

  void _toast(CloudyToastVariant variant, String title, String message) {
    CloudyToast.show(context, variant: variant, title: title, message: message);
  }

  void _setPalette(bool open) => setState(() {
    if (open && !_palette) _query = '';
    _palette = open;
  });

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final apple = switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };
    return GalleryPage(
      title: 'Overlays',
      subtitle: 'Last: $_last',
      children: [
        GallerySection(
          title: 'Dialogs',
          children: [
            CloudyCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: CloudySpace.s4,
                children: [
                  const GalleryCardHead(
                    'Q4 pricing page',
                    detail: 'Draft · edited 3 minutes ago',
                  ),
                  Wrap(
                    spacing: CloudySpace.s2,
                    runSpacing: CloudySpace.s2,
                    children: [
                      CloudyButton(
                        key: _show('modal'),
                        label: 'Discard draft',
                        variant: CloudyButtonVariant.secondary,
                        onPressed: _discard,
                      ),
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
                  onPressed: () => _toast(
                    CloudyToastVariant.success,
                    'Deploy complete',
                    'Production runs checkout v3.2.1.',
                  ),
                ),
                CloudyButton(
                  label: 'Check quota',
                  variant: CloudyButtonVariant.secondary,
                  onPressed: () => _toast(
                    CloudyToastVariant.warning,
                    'Build minutes at 90%',
                    'New builds queue once the cycle runs out.',
                  ),
                ),
                CloudyButton(
                  label: 'Run tests',
                  variant: CloudyButtonVariant.secondary,
                  onPressed: () => _toast(
                    CloudyToastVariant.danger,
                    'Build 4813 failed',
                    '3 tests failed in ledger.',
                  ),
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
                CloudyTooltip(
                  message: 'Copy deploy link',
                  child: CloudyButton(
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
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Command palette',
          children: [
            Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CloudyButton(
                  label: 'Search commands',
                  icon: CloudyIcons.search,
                  variant: CloudyButtonVariant.secondary,
                  onPressed: () => _setPalette(true),
                ),
                Text('or press', style: CloudyType.sm.copyWith(color: p.text3)),
                CloudyKeycap(label: apple ? '⌘' : 'Ctrl'),
                const CloudyKeycap(label: 'K'),
              ],
            ),
            CloudyCommandPalette(
              open: _palette,
              onOpenChanged: _setPalette,
              query: _query,
              onQueryChanged: (query) => setState(() => _query = query),
              placeholder: 'Search commands',
              groups: [
                CloudyPaletteGroup('Navigate', [
                  CloudyPaletteItem(
                    label: 'Go to logs',
                    icon: CloudyIcons.terminal,
                    keys: const ['G', 'L'],
                    onPressed: () => _heard('Went to logs'),
                  ),
                  CloudyPaletteItem(
                    label: 'Go to settings',
                    icon: CloudyIcons.settings,
                    keys: const ['G', 'S'],
                    onPressed: () => _heard('Went to settings'),
                  ),
                ]),
                CloudyPaletteGroup('Deploy', [
                  CloudyPaletteItem(
                    label: 'Redeploy production',
                    icon: CloudyIcons.refresh,
                    onPressed: () => _heard('Redeploy queued'),
                  ),
                  CloudyPaletteItem(
                    label: 'Roll back checkout',
                    icon: CloudyIcons.undo,
                    onPressed: () => _heard('Rollback queued'),
                  ),
                ]),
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
