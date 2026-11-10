// The gallery's navigation page: a team workspace. The tab bar carries the
// app's four sections, the nav rail the workspace's sections along the start
// edge (folded on a phone, where it draws no chevron), and in between a
// breadcrumb and underline tabs over the members, the activity and the
// pending invites.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:material_ui/material_ui.dart';

/// The workspace's sections, in rail and underline-tab order.
const List<String> _sections = ['Members', 'Activity', 'Invites'];

final List<CloudyNavGroup> _groups = [
  CloudyNavGroup(
    label: 'Workspace',
    items: [
      CloudyNavItem(
        'Members',
        icon: CloudyIcons.user,
        badge: '${_members.length}',
      ),
      CloudyNavItem('Activity', icon: CloudyIcons.bell),
      CloudyNavItem('Invites', icon: CloudyIcons.plus),
    ],
  ),
];

const List<CloudyTabBarItem> _tabItems = [
  CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
  CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox', badge: '3'),
  CloudyTabBarItem(icon: CloudyIcons.folder, label: 'Files'),
  CloudyTabBarItem(icon: CloudyIcons.user, label: 'You'),
];

typedef _Member = ({
  String name,
  String role,
  CloudyAvatarPresence presence,
  bool owner,
});

const List<_Member> _members = [
  (
    name: 'Mia Chen',
    role: 'Platform lead',
    presence: CloudyAvatarPresence.online,
    owner: true,
  ),
  (
    name: 'Jonas Weber',
    role: 'Backend',
    presence: CloudyAvatarPresence.away,
    owner: false,
  ),
  (
    name: 'Priya Raman',
    role: 'Site reliability',
    presence: CloudyAvatarPresence.busy,
    owner: false,
  ),
  (
    name: 'Tomás Ortega',
    role: 'Frontend',
    presence: CloudyAvatarPresence.online,
    owner: false,
  ),
  (
    name: 'Aiko Tanaka',
    role: 'Design',
    presence: CloudyAvatarPresence.offline,
    owner: false,
  ),
];

const List<(String, String)> _activity = [
  ('Mia Chen', 'promoted checkout v3.2.1 to production · 4 min ago'),
  ('Priya Raman', 'acknowledged the billing latency alert · 22 min ago'),
  ('Jonas Weber', 'opened a pull request on ledger · 1 h ago'),
  ('Tomás Ortega', 'rotated the staging API key · yesterday'),
];

const List<(String, String, String)> _inbox = [
  ('Mia Chen', 'approved the canary for checkout v3.2.1', '4 min ago'),
  ('Priya Raman', 'acknowledged the billing latency alert', '22 min ago'),
  ('Jonas Weber', 'opened a pull request on ledger', '1 h ago'),
  ('Tomás Ortega', 'rotated the staging API key', 'yesterday'),
];

const List<(CloudyIcons, String, String)> _files = [
  (CloudyIcons.file, 'deploy/checkout.yaml', '2.1 kB'),
  (CloudyIcons.terminal, 'rollback.sh', '640 B'),
  (CloudyIcons.code, 'checkout:3.2.1', 'image manifest'),
];

/// The navigation page.
class NavigationPage extends StatefulWidget {
  /// Constructs the page.
  const NavigationPage({super.key});

  @override
  State<NavigationPage> createState() => _NavigationPageState();
}

class _NavigationPageState extends State<NavigationPage> {
  int _tab = 0;
  int _section = 0;
  bool? _folded;
  bool _emailOnFailure = true;
  bool _weeklyDigest = false;

  @override
  Widget build(BuildContext context) {
    // The rail's chevron is a desktop control: its dartdoc has a layout under
    // 768px pass null, and the folded rail stays as the page's section list.
    final wide = MediaQuery.sizeOf(context).width >= 768;
    return GalleryPage(
      title: _tab == 0 ? 'Workspace' : _tabItems[_tab].label,
      subtitle: _tab == 0 ? _sections[_section] : 'Acme',
      cta: CloudyBarItem(
        label: 'Invite',
        onPressed: () => setState(() {
          _tab = 0;
          _section = 2;
        }),
      ),
      tabBar: CloudyTabBar(
        selectedIndex: _tab,
        onSelected: (i) => setState(() => _tab = i),
        items: _tabItems,
      ),
      side: _tab == 0
          ? CloudyNavRail(
              brand: const CloudyNavBrand(name: 'Acme'),
              groups: _groups,
              selectedIndex: _section,
              onSelected: (i) => setState(() => _section = i),
              collapsed: wide ? (_folded ?? false) : true,
              onCollapsedChanged: wide
                  ? (value) => setState(() => _folded = value)
                  : null,
            )
          : null,
      children: switch (_tab) {
        0 => _workspace(context),
        1 => const [_Inbox()],
        2 => const [_Files()],
        _ => [
          _You(
            emailOnFailure: _emailOnFailure,
            onEmailChanged: (v) => setState(() => _emailOnFailure = v),
            weeklyDigest: _weeklyDigest,
            onDigestChanged: (v) => setState(() => _weeklyDigest = v),
          ),
        ],
      },
    );
  }

  List<Widget> _workspace(BuildContext context) => [
    CloudyBreadcrumb(
      // The full trail needs a wide page; on a phone the root and the current
      // section are the two crumbs that fit beside a folded rail.
      items: MediaQuery.sizeOf(context).width >= 768
          ? ['Acme', 'Workspace', _sections[_section]]
          : ['Acme', _sections[_section]],
      onSelected: (i) {
        // The root crumb leaves this screen; the workspace crumb goes back to
        // the section it names. The current crumb is not tappable.
        if (i == 0) Navigator.maybePop(context);
        if (i == 1) setState(() => _section = 0);
      },
    ),
    CloudyTabs(
      tabs: [
        CloudyTab('Members', badge: '${_members.length}'),
        const CloudyTab('Activity'),
        const CloudyTab('Invites'),
      ],
      selectedIndex: _section,
      onSelected: (i) => setState(() => _section = i),
    ),
    switch (_section) {
      0 => const _Members(),
      1 => const _Activity(),
      _ => CloudyEmptyState(
        icon: CloudyIcons.user,
        title: 'No pending invites',
        lede: 'Invite someone by email; they join as a viewer.',
        action: CloudyButton(
          label: 'Invite member',
          icon: CloudyIcons.plus,
          onPressed: () => CloudyToast.show(
            context,
            variant: CloudyToastVariant.success,
            title: 'Invite link ready',
            message: 'It lets one person join Acme as a viewer for 7 days.',
          ),
        ),
      ),
    },
  ];
}

class _Members extends StatelessWidget {
  const _Members();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.s4,
      children: [
        for (final m in _members)
          Row(
            spacing: CloudySpace.s3,
            children: [
              CloudyAvatar(
                label: galleryInitials(m.name),
                semanticLabel: m.name,
                presence: m.presence,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name,
                      style: CloudyType.base.copyWith(color: p.text),
                    ),
                    Text(m.role, style: CloudyType.sm.copyWith(color: p.text3)),
                  ],
                ),
              ),
              CloudyTag(
                m.owner ? 'owner' : 'member',
                variant: m.owner
                    ? CloudyTagVariant.accent
                    : CloudyTagVariant.standard,
              ),
            ],
          ),
      ],
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.s4,
      children: [
        for (final (who, what) in _activity)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CloudySpace.s3,
            children: [
              CloudyAvatar(
                label: galleryInitials(who),
                semanticLabel: who,
                size: CloudyAvatarSize.sm,
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$who ',
                        style: const TextStyle(fontWeight: CloudyType.w600),
                      ),
                      TextSpan(text: what),
                    ],
                  ),
                  style: CloudyType.sm.copyWith(color: p.text2),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Inbox extends StatelessWidget {
  const _Inbox();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return GallerySection(
      title: 'Latest',
      lede: 'Mentions, approvals and failures from the last day.',
      children: [
        for (final (who, what, at) in _inbox)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CloudySpace.s3,
            children: [
              CloudyAvatar(
                label: galleryInitials(who),
                semanticLabel: who,
                size: CloudyAvatarSize.sm,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: CloudySpace.s1,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$who ',
                            style: const TextStyle(fontWeight: CloudyType.w600),
                          ),
                          TextSpan(text: what),
                        ],
                      ),
                      style: CloudyType.sm.copyWith(color: p.text2),
                    ),
                    Text(at, style: CloudyType.xs.copyWith(color: p.text3)),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Files extends StatelessWidget {
  const _Files();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return GallerySection(
      title: 'Recent files',
      lede: 'The release this workspace last shipped.',
      children: [
        for (final (icon, name, detail) in _files)
          Row(
            spacing: CloudySpace.s3,
            children: [
              CloudyIcon(icon, size: CloudyIconSize.lg),
              Expanded(
                child: Text(
                  name,
                  style: CloudyType.data.copyWith(color: p.text),
                ),
              ),
              Text(detail, style: CloudyType.sm.copyWith(color: p.text3)),
            ],
          ),
      ],
    );
  }
}

class _You extends StatelessWidget {
  const _You({
    required this.emailOnFailure,
    required this.onEmailChanged,
    required this.weeklyDigest,
    required this.onDigestChanged,
  });

  final bool emailOnFailure;
  final ValueChanged<bool> onEmailChanged;
  final bool weeklyDigest;
  final ValueChanged<bool> onDigestChanged;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return GallerySection(
      title: 'Your account',
      children: [
        Row(
          spacing: CloudySpace.s3,
          children: [
            CloudyAvatar(
              label: galleryInitials('Mia Chen'),
              semanticLabel: 'Mia Chen',
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mia Chen',
                    style: CloudyType.base.copyWith(color: p.text),
                  ),
                  Text(
                    'Platform lead · Acme',
                    style: CloudyType.sm.copyWith(color: p.text3),
                  ),
                ],
              ),
            ),
            const CloudyTag('owner', variant: CloudyTagVariant.accent),
          ],
        ),
        CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: 'Email me on failure',
              description: 'Only for services you own.',
              value: emailOnFailure,
              onChanged: onEmailChanged,
            ),
            CloudySettingRow(
              label: 'Weekly digest',
              description: 'Every Monday, the workspace at a glance.',
              value: weeklyDigest,
              onChanged: onDigestChanged,
            ),
          ],
        ),
      ],
    );
  }
}
