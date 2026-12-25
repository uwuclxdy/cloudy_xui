// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's navigation page: a team workspace. The tab bar carries the
// app's four sections; under Home tabs reach the members, the activity and the
// pending invites. The workspace's admin sections, which nothing else on the
// page reaches, sit in the start drawer the top bar's menu opens: one
// navigation set on screen.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:material_ui/material_ui.dart';

/// The workspace's sections, in underline-tab order.
const List<String> _sections = ['Members', 'Activity', 'Invites'];

/// The workspace's admin sections, in the drawer's order: only it reaches them.
const List<CloudySelectOption<int>> _admin = [
  CloudySelectOption(
    value: 0,
    label: 'Settings',
    leading: CloudyIcon(CloudyIcons.settings),
  ),
  CloudySelectOption(
    value: 1,
    label: 'Billing',
    leading: CloudyIcon(CloudyIcons.file),
  ),
  CloudySelectOption(
    value: 2,
    label: 'Audit log',
    leading: CloudyIcon(CloudyIcons.lock),
  ),
];

/// A seat's monthly price, in euros.
const int _seatPrice = 12;

const List<(String, String)> _audit = [
  ('Mia Chen', 'moved the workspace to the Team plan · 2 days ago'),
  ('Priya Raman', 'required two-factor sign-in · last week'),
  ('Jonas Weber', 'revoked the CI deploy key · last week'),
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

  /// The admin section Home shows instead of the underline tabs; null shows
  /// the tabs.
  int? _adminSection;
  bool _emailOnFailure = true;
  bool _weeklyDigest = false;
  bool _twoFactor = true;
  bool _guests = false;

  /// Shows a workspace section: [section] of the tabs, or with [admin] that
  /// admin section.
  void _show({int section = 0, int? admin}) => setState(() {
    _tab = 0;
    _section = section;
    _adminSection = admin;
  });

  @override
  Widget build(BuildContext context) {
    final admin = _adminSection;
    return GalleryPage(
      title: _tab == 0 ? 'Workspace' : _tabItems[_tab].label,
      subtitle: _tab != 0
          ? 'Acme'
          : admin == null
          ? _sections[_section]
          : _admin[admin].label,
      cta: CloudyBarItem(label: 'Invite', onPressed: () => _show(section: 2)),
      tabBar: CloudyTabBar(
        selectedIndex: _tab,
        onSelected: (i) => setState(() {
          _tab = i;
          _adminSection = null;
        }),
        items: _tabItems,
      ),
      drawer: Builder(
        builder: (context) => ListView(
          padding:
              MediaQuery.paddingOf(context) +
              const EdgeInsets.all(CloudySpace.edge),
          children: [
            CloudyChoices<int>(
              value: admin,
              semanticLabel: 'Admin',
              options: _admin,
              onChanged: (i) {
                _show(admin: i);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      children: switch (_tab) {
        0 => _workspace(),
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

  List<Widget> _workspace() => switch (_adminSection) {
    null => _tabbed(),
    0 => [
      CloudyBlock(
        children: [
          CloudySettingRow(
            label: 'Require two-factor sign-in',
            description: 'Members without it set it up at next sign-in.',
            value: _twoFactor,
            onChanged: (v) => setState(() => _twoFactor = v),
          ),
          CloudySettingRow(
            label: 'Allow guest viewers',
            description: 'Guests see dashboards, never secrets.',
            value: _guests,
            onChanged: (v) => setState(() => _guests = v),
          ),
        ],
      ),
    ],
    1 => [
      CloudyInfoTable(
        rows: [
          CloudyInfoRow(
            key: 'Plan',
            value: 'Team, €$_seatPrice a seat a month',
          ),
          CloudyInfoRow(key: 'Seats', value: '${_members.length}'),
          CloudyInfoRow(
            key: 'Next invoice',
            value: '€${_members.length * _seatPrice} on Dec 1',
          ),
        ],
      ),
    ],
    _ => [const _Feed(_audit)],
  };

  List<Widget> _tabbed() => [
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
      1 => const _Feed(_activity),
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

/// A feed of who did what: the activity, the audit log.
class _Feed extends StatelessWidget {
  const _Feed(this.entries);

  final List<(String, String)> entries;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.s4,
      children: [
        for (final (who, what) in entries)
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
        CloudyBlock(
          children: [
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
