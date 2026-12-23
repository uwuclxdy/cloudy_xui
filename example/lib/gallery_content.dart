// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's content page: one release mid-rollout. A maintenance page
// notice, the release head with its tags and approvers, the notice strips
// (one alone, a stacked pair of page notices, one a switch row shows and
// folds away), the rollout's
// spinner and progress, its details, its canary runner with a copyable host,
// a zoomable screenshot slot, the config
// diff, the rollback script, the rollout's write-up, the edge log with its
// annotations, and an activity feed still loading its older rows.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const String _rollback = '''
xui deploy rollback checkout \\
  --to v3.2.0 \\
  --region eu-west-1 \\
  --drain 30s''';

const String _log = '''
14:02:08 build 4812 queued on runner eu-7
14:02:09 build started, cache hit 92%
14:02:51 image pushed checkout:3.2.1
14:03:04 canary 1 of 12 nodes healthy
14:05:10 canary passed, p99 171 ms
14:05:12 rollout started, batch size 2
14:06:40 6 of 12 nodes on v3.2.1''';

/// The write-up's fix: wait for the drain before the health check reads.
const String _drainWait = r'''
until xui drain status checkout | rg -q done; do
  sleep 2
done
curl -fsS "$canary/healthz"''';

/// The canary runner's address, long enough to wrap at a dot on a phone.
const String _runnerHost = 'runner-eu-7.checkout.tail1234abcd.ts.net:8443';

/// The config diff: each line and whether it was added, removed or kept.
const List<(String, CloudyDiffVariant?)> _diff = [
  ('service: checkout', null),
  ('  image: checkout:3.2.0', CloudyDiffVariant.remove),
  ('  image: checkout:3.2.1', CloudyDiffVariant.add),
  ('  replicas: 8', CloudyDiffVariant.remove),
  ('  replicas: 12', CloudyDiffVariant.add),
  ('  health: /healthz', null),
];

/// The content page.
class ContentPage extends StatefulWidget {
  /// Constructs the page.
  const ContentPage({super.key});

  @override
  State<ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<ContentPage> {
  bool _notice = true;
  bool _canaryUp = false;

  Future<void> _copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  void _toast(String title) => CloudyToast.show(
    context,
    title: title,
    message: 'The strip leaves once its cause clears.',
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return GalleryPage(
      title: 'Release',
      subtitle: 'checkout',
      cta: CloudyBarItem(
        label: 'Promote',
        onPressed: () => CloudyToast.show(
          context,
          title: 'Promotion queued',
          message: 'v3.2.1 goes to us-east-1 once eu-west-1 finishes.',
        ),
      ),
      children: [
        if (_notice)
          CloudyCallout(
            variant: CloudyCalloutVariant.warning,
            pageNotice: true,
            title: 'Maintenance on Saturday',
            body:
                'Deploys queue from 02:00 to 04:00 UTC while the build fleet '
                'is upgraded.',
            onDismiss: () => setState(() => _notice = false),
            dismissLabel: 'Dismiss notice',
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: CloudySpace.s3,
          children: [
            const CloudyLabel('Release', tone: CloudyLabelTone.eyebrow),
            Text(
              'checkout v3.2.1',
              style: CloudyType.x2l.copyWith(color: p.text),
            ),
            const Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s2,
              children: [
                CloudyTag(
                  'rolling out',
                  variant: CloudyTagVariant.info,
                  dot: true,
                ),
                CloudyTag('canary passed', variant: CloudyTagVariant.success),
                CloudyTag('main'),
              ],
            ),
            Row(
              spacing: CloudySpace.s2,
              children: [
                CloudyAvatar(
                  label: galleryInitials('Mia Chen'),
                  semanticLabel: 'Mia Chen',
                  size: CloudyAvatarSize.sm,
                ),
                CloudyAvatar(
                  label: galleryInitials('Priya Raman'),
                  semanticLabel: 'Priya Raman',
                  size: CloudyAvatarSize.sm,
                ),
                const CloudyAvatar(
                  label: '+2',
                  size: CloudyAvatarSize.sm,
                  variant: CloudyAvatarVariant.more,
                  semanticLabel: '2 more approvers',
                ),
                Text(
                  'Approved by 4',
                  style: CloudyType.sm.copyWith(color: p.text3),
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Notice strips',
          lede: 'One line each; the detail is read aloud, never drawn.',
          children: [
            CloudyCallout(
              strip: true,
              variant: CloudyCalloutVariant.warning,
              body: 'Could not check for missed messages',
              detail: 'eu-west-1 did not answer in time. Try again.',
              actions: [
                CloudyButton(
                  label: 'Retry',
                  onPressed: () => _toast('Checking for missed messages'),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CloudyCallout(
                  strip: true,
                  pageNotice: true,
                  variant: CloudyCalloutVariant.danger,
                  body: 'The log stream dropped',
                  detail: 'The runner closed the connection. Reconnect.',
                  actions: [
                    CloudyButton(
                      label: 'Reconnect',
                      onPressed: () => _toast('Reconnecting the log stream'),
                    ),
                  ],
                ),
                CloudyCallout(
                  strip: true,
                  pageNotice: true,
                  variant: CloudyCalloutVariant.warning,
                  body: 'A long build log did not load',
                  actions: [
                    CloudyButton(
                      label: 'Reload',
                      onPressed: () => _toast('Reloading the build log'),
                    ),
                  ],
                ),
              ],
            ),
            CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Canary reachable',
                  description: 'Off shows the strip; on folds it away.',
                  value: _canaryUp,
                  onChanged: (v) => setState(() => _canaryUp = v),
                ),
              ],
            ),
            CloudyCallout(
              strip: true,
              shown: !_canaryUp,
              variant: CloudyCalloutVariant.danger,
              body: 'The canary stopped answering',
              actions: [
                CloudyButton(
                  label: 'Ping',
                  onPressed: () => setState(() => _canaryUp = true),
                ),
              ],
            ),
          ],
        ),
        CloudyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.s3,
            children: [
              const GalleryCardHead(
                'Rolling out to eu-west-1',
                detail: '6 of 12 nodes · about 2 minutes left',
              ),
              const CloudyProgress(value: 0.5, semanticLabel: 'Rollout'),
              CloudyDisclosure(
                title: 'Current step',
                child: Row(
                  spacing: CloudySpace.s3,
                  children: [
                    const CloudySpinner(semanticLabel: 'Draining nodes'),
                    Expanded(
                      child: Text(
                        'Draining 2 nodes in eu-west-1b',
                        style: CloudyType.sm.copyWith(color: p.text2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        GalleryGrid(
          minWidth: 300,
          children: [
            const GallerySection(
              title: 'Details',
              children: [
                CloudyInfoTable(
                  rows: [
                    CloudyInfoRow(key: 'Commit', value: '4f2a9c1'),
                    CloudyInfoRow(key: 'Branch', value: 'main'),
                    CloudyInfoRow(key: 'Author', value: 'Mia Chen'),
                    CloudyInfoRow(key: 'Started', value: '14:02 UTC'),
                    CloudyInfoRow(key: 'Build time', value: '3 min 41 s'),
                  ],
                ),
              ],
            ),
            GallerySection(
              title: 'Trailing info table',
              children: [
                CloudyCard(
                  // The app's shape: a card with no inset of its own, its
                  // title and the space under the table the sample's; the
                  // table's content 20 in, its hairlines to the card's edges.
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(
                          CloudySpace.s5,
                          CloudySpace.s5,
                          CloudySpace.s5,
                          0,
                        ),
                        child: GalleryCardHead('Canary runner'),
                      ),
                      CloudyInfoTable(
                        layout: CloudyInfoLayout.trailing,
                        rows: [
                          const CloudyInfoRow(key: 'Name', value: 'eu-7'),
                          const CloudyInfoRow.text(
                            key: 'Access',
                            text: 'Pulls images and drains nodes in eu-west-1',
                          ),
                          CloudyInfoRow.child(
                            key: 'Host',
                            child: CloudyCopyChip(
                              value: _runnerHost,
                              onCopy: () => _copy(_runnerHost),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CloudySpace.s5),
                    ],
                  ),
                ),
              ],
            ),
            const GallerySection(
              title: 'Checkout page after the release',
              children: [
                CloudyZoomImage(
                  child: CloudyImagePlaceholder(
                    label: 'checkout screenshot',
                    aspectRatio: 16 / 10,
                  ),
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Config change',
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CloudyCodeHead(
                  fileName: 'deploy/checkout.yaml',
                  language: 'yaml',
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.well,
                    border: Border.all(color: p.lineSoft),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(CloudyRadii.r1),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(CloudySpace.s4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: CloudySpace.s1,
                      children: [
                        for (final (line, variant) in _diff)
                          if (variant == null)
                            Text(
                              line,
                              style: CloudyType.code.copyWith(color: p.text2),
                            )
                          else
                            CloudyDiffMark(text: line, variant: variant),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            CloudyDisclosure(
              title: 'Rollback plan',
              child: CloudyCodeBlock(
                code: _rollback,
                fileName: 'rollback.sh',
                language: 'bash',
                onCopy: () => _copy(_rollback),
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'Write-up',
          children: [
            CloudyProse(
              children: [
                const CloudyProseHeading(
                  level: 1,
                  text: 'Why the canary stalled',
                ),
                CloudyProseParagraph(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'The rollout drained with '),
                      CloudyProse.code('--drain 30s'),
                      const TextSpan(text: ', so the '),
                      TextSpan(
                        text: 'first',
                        style: TextStyle(
                          fontWeight: CloudyType.w600,
                          color: p.text,
                        ),
                      ),
                      const TextSpan(
                        text: ' node kept its old pods for one more pass.',
                      ),
                    ],
                  ),
                ),
                const CloudyProseHeading(
                  level: 2,
                  text: 'The health check ran too early',
                ),
                CloudyProseList(
                  items: [
                    CloudyProseParagraph(
                      const TextSpan(
                        text: 'it read the status before the drain finished',
                      ),
                    ),
                    CloudyProse(
                      children: [
                        CloudyProseParagraph(
                          const TextSpan(text: 'it retried on a fixed sleep'),
                        ),
                        CloudyProseList(
                          items: [
                            CloudyProseParagraph(
                              const TextSpan(text: 'no backoff'),
                            ),
                            CloudyProseParagraph(
                              const TextSpan(text: 'no jitter'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const CloudyProseHeading(level: 3, text: 'The fix'),
                CloudyProseList(
                  ordered: true,
                  items: [
                    CloudyProseParagraph(
                      const TextSpan(text: 'wait for the drain to report done'),
                    ),
                    CloudyProseParagraph(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'read '),
                          CloudyProse.code('/healthz'),
                          const TextSpan(text: ' once the pods are ready'),
                        ],
                      ),
                    ),
                    CloudyProseParagraph(
                      const TextSpan(text: 'retry with backoff'),
                    ),
                  ],
                ),
                CloudyCodeBlock(
                  code: _drainWait,
                  fileName: 'drain.sh',
                  language: 'bash',
                  onCopy: () => _copy(_drainWait),
                ),
                const CloudyProseHeading(
                  level: 4,
                  text: 'What each health check returns',
                ),
                const CloudyDataTable(
                  columns: [
                    CloudyTableColumn(label: 'Check'),
                    CloudyTableColumn(label: 'Result'),
                  ],
                  rows: [
                    CloudyTableRow(
                      key: 'early',
                      cells: [Text('before the drain'), Text('503 draining')],
                    ),
                    CloudyTableRow(
                      key: 'ready',
                      cells: [Text('pods ready'), Text('200 ok')],
                    ),
                  ],
                ),
                CloudyProseQuote(
                  child: CloudyProseParagraph(
                    const TextSpan(
                      text: 'Never promote while a drain is still running.',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const GallerySection(
          title: 'Edge log',
          children: [
            CloudyAnnot(label: 'rollout'),
            CloudyLogView(
              head: CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
              text: _log,
            ),
            CloudyAnnot(
              variant: CloudyAnnotVariant.mark,
              child: Text('14:05:10 canary passed, p99 171 ms'),
            ),
          ],
        ),
        const GallerySection(title: 'Activity', children: [_Feed()]),
      ],
    );
  }
}

/// The release's activity: the loaded rows, then the older ones still on
/// their way as skeletons shaped like a row.
class _Feed extends StatelessWidget {
  const _Feed();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.s4,
      children: [
        for (final (who, what) in const [
          ('Mia Chen', 'started the rollout to eu-west-1'),
          ('Priya Raman', 'approved the canary'),
        ])
          Row(
            spacing: CloudySpace.s3,
            children: [
              CloudyAvatar(
                label: galleryInitials(who),
                semanticLabel: who,
                size: CloudyAvatarSize.sm,
              ),
              Expanded(
                child: Text(
                  '$who $what',
                  style: CloudyType.sm.copyWith(color: p.text2),
                ),
              ),
            ],
          ),
        Semantics(
          label: 'Loading older activity',
          child: const Row(
            spacing: CloudySpace.s3,
            children: [
              CloudySkeleton(width: CloudySpace.s8, height: CloudySpace.s8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s2,
                children: [
                  CloudySkeleton(width: 180, height: CloudySpace.s3),
                  CloudySkeleton(width: 120, height: CloudySpace.s3),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
