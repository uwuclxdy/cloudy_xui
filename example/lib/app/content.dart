// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What the app finds when it opens: the sessions of Mira Holt, who keeps a
// small shop and the machines behind it running. A real app reads all of it
// from its computer.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/step_details.dart';

/// The question of the login session, asked again in the list.
const String cookieQuestion = 'Which cookie should win when both are set?';

/// The command of the docs session.
const String publishCommand =
    'npm run build && rsync -a --delete dist/ docs@web:/srv/docs';

/// The sessions, in no order of their own: the list sorts them.
List<Session> firstSessions() => [
  Session(
    const SessionCard(
      id: 'login',
      name: 'Fix the login loop',
      account: 'work',
      folder: 'web-shop',
      branch: 'fix/login-cookies',
      state: CloudyMarkState.waiting,
      when: 'now',
      says: cookieQuestion,
      memory: 0.62,
      steps: 6,
      done: 4,
    ),
    said: _login(),
  ),
  _docs(),
  Session(
    const SessionCard(
      id: 'images',
      name: 'Move images to the new bucket',
      account: 'work',
      folder: 'web-shop',
      branch: 'image-bucket',
      state: CloudyMarkState.working,
      when: '2 min',
      says: 'Copying 1,204 of 3,310 files',
      memory: 0.38,
      steps: 5,
      done: 2,
      speed: 58,
    ),
    said: [
      Asked('Move the product photos to the new bucket, smallest first'),
      Did([
        shellStep('Counted the photos', 'ls photos | wc -l', '3310'),
        shellStep('Copied ten as a test', 'node copy.js --only 10', copyLog),
        runningStep('Copying the rest', 'node copy.js', seconds: 96),
      ]),
    ],
  ),
  _tests(),
  Session(
    const SessionCard(
      id: 'upgrade',
      name: 'Upgrade to Flutter 3.50',
      account: 'home',
      folder: 'notes-app',
      branch: 'flutter-3.50',
      state: CloudyMarkState.stopped,
      when: '26 min',
      says: 'The build stopped on a missing icon font',
      memory: 0.84,
      steps: 6,
      done: 3,
    ),
    said: [
      Asked('Take the notes app to Flutter 3.50'),
      Did([
        shellStep('Moved to 3.50', 'fvm use 3.50.0', 'Project now uses 3.50.0'),
        changeStep('Edited pubspec.yaml', 'pubspec.yaml', pubspecChange),
        shellStep('Built the app', 'flutter build apk', fontLog, failed: true),
      ]),
      Broke('The build stopped.', 'The font for the icons is missing.'),
    ],
  ),
  Session(
    const SessionCard(
      id: 'rename',
      name: 'Rename the settings page',
      account: 'work',
      folder: 'notes-app',
      state: CloudyMarkState.unread,
      when: '1 h',
      says: 'Done. 3 files changed',
      memory: 0.17,
    ),
    said: [
      Asked('Call the settings page Preferences, everywhere'),
      Fresh(),
      Told(
        'Done. The page, its menu entry and the two links to it say '
        '**Preferences** now. The address stayed `/settings`, so old '
        'bookmarks go on working.',
      ),
    ],
  ),
  Session(
    const SessionCard(
      id: 'backup',
      name: 'Find why the backup is slow',
      account: 'spare',
      folder: 'home-server',
      state: CloudyMarkState.done,
      when: '3 h',
      says: 'Two jobs read the same disk',
      memory: 0.44,
    ),
    said: [
      Asked('The nightly backup takes six hours. It was one last year. Why?'),
      Did([
        shellStep('Read the timers', 'systemctl list-timers', timers),
        shellStep('Tested the disk', 'smartctl -a /dev/sda', diskLog),
      ]),
      Told(backupAnswer),
    ],
  ),
  Session(
    const SessionCard(
      id: 'summer',
      name: 'Plan the summer release',
      account: 'work',
      folder: 'notes-app',
      branch: 'summer',
      state: CloudyMarkState.done,
      when: 'yesterday',
      says: 'Here is the plan in four parts',
      memory: 0.26,
    ),
    said: [
      Asked('Plan the summer release'),
      Asked('Mira, Jon and Ada are free from 18 May'),
      Did([readStep('Read roadmap.md', 'roadmap.md', roadmap)]),
      Told(releaseAnswer),
    ],
  ),
  Session(
    const SessionCard(
      id: 'branches',
      name: 'Clean up old branches',
      account: 'home',
      folder: 'price-log',
      state: CloudyMarkState.ended,
      when: 'yesterday',
      says: 'Deleted 14 branches',
    ),
  ),
  Session(
    const SessionCard(
      id: 'photos',
      name: 'Sort the photo folders',
      account: 'home',
      folder: 'home-server',
      state: CloudyMarkState.unknown,
      when: 'Mon',
      says: 'The server was switched off',
    ),
  ),
];

Session _docs() {
  final publish = Request(
    purpose: 'Put the built pages on the server',
    runs: 'Putting the docs online',
    ran: 'Put the docs online',
    command: publishCommand,
    output: 'sent 214 files, deleted 3',
    risk: const CloudyRisk(
      CloudyRiskLevel.caution,
      'Deletes pages on the server that are gone here.',
    ),
  );
  return Session(
    SessionCard(
      id: 'docs',
      name: 'Publish the new docs',
      account: 'spare',
      folder: 'docs-site',
      state: CloudyMarkState.waiting,
      when: '1 min',
      says: publish.purpose,
      ask: publish,
      memory: 0.31,
      steps: 5,
      done: 4,
    ),
    said: [
      Asked('Build the docs and put them on the server'),
      Did([
        readStep('Read deploy.md', 'deploy.md', deployNotes),
        shellStep('Built the docs', 'npm run build', buildLog),
      ]),
      Told('The build is done: **214 pages**, none of them broken.'),
      Did(const [], asks: publish),
    ],
  );
}

Session _tests() {
  final keep = Request(
    purpose: 'Keep the new tests',
    runs: 'Keeping the new tests',
    ran: 'Kept the new tests',
    command: 'git commit -am "Test the price parser"',
    output: '1 file changed, 48 tests',
    always: 'git commit ...',
    risk: const CloudyRisk(CloudyRiskLevel.safe, 'Changes nothing online.'),
  );
  return Session(
    SessionCard(
      id: 'tests',
      name: 'Write tests for the price parser',
      account: 'home',
      folder: 'price-log',
      state: CloudyMarkState.waiting,
      when: '4 min',
      says: keep.purpose,
      ask: keep,
      memory: 0.21,
      steps: 4,
      done: 3,
    ),
    said: [
      Asked('The price parser has no tests. Write them.'),
      Did([
        readStep('Read price.dart', 'price.dart', priceCode),
        changeStep('Wrote price_test.dart', 'price_test.dart', testsChange),
        shellStep('Ran 48 tests', 'dart test', '00:01 +48: All tests passed!'),
      ], asks: keep),
    ],
  );
}

List<Said> _login() => [
  Asked('People get logged out at the checkout. Find out why.'),
  Told(
    'I can reproduce it. After a login the shop sets two cookies with the '
    'same name, one for the whole site and one for the checkout. The browser '
    'sends the old one first.',
  ),
  Did([
    readStep('Read session.ts', 'auth/session.ts', sessionCode),
    changeStep('Edited session.ts', 'auth/session.ts', sessionChange),
    shellStep('Ran the login tests', 'npm test -- login', testLog(196)),
  ]),
  Told(
    'The checkout cookie is never cleared. This removes it on every login:\n\n'
    '```auth/session.ts\n'
    'export function login(res, user) {\n'
    "  res.clearCookie('sid', { path: '/checkout' });\n"
    "  res.cookie('sid', sign(user), cookieOptions);\n"
    '}\n'
    '```',
  ),
  Asked('Nice. Does that also cover people who are logged in right now?'),
  Told(
    'Not yet. They keep the old cookie until it runs out, up to 30 days. I '
    'can also clear it on the next page they open.',
  ),
  Asked('Do that. And add a test for it.'),
  Did([
    changeStep('Edited middleware.ts', 'auth/middleware.ts', middlewareChange),
    shellStep('Ran the login tests', 'npm test -- login', testLog(198)),
  ]),
  Question([
    const CloudyQuestion(
      cookieQuestion,
      options: [
        CloudyQuestionOption('The newest one', note: 'Nobody gets logged out'),
        CloudyQuestionOption(
          'The one for the whole site',
          note: 'Some people log in once more',
        ),
        CloudyQuestionOption(
          'Neither, ask for a login',
          note: 'Safest, everybody logs in once more',
        ),
      ],
    ),
  ]),
];

/// The names the list tells its accounts by.
const List<String> folders = [
  'web-shop',
  'docs-site',
  'price-log',
  'notes-app',
  'home-server',
];

/// Why the backup is slow: with a table, a list in a list and a quotation.
const String backupAnswer = '''
Two jobs read the same disk at the same time.

## What happens at night

The photo copy starts at **01:00**, the backup at **01:30**. From then on the disk mostly moves its head between the two:

| Time | Backup | Photo copy | Waiting |
|---|---|---|---|
| 01:15 | - | 141 MB/s | 4% |
| 01:45 | 11 MB/s | 23 MB/s | 91% |
| 03:00 | 9 MB/s | 25 MB/s | 94% |
| 05:30 | 118 MB/s | - | 12% |

Once the copy ends at 05:10, the backup is ten times as fast.

## What I would change

1. Start the photo copy after the backup. The backup then takes about **50 minutes**.
2. Let the copy step back when something else needs the disk:
   - `ionice -c3` for the copy
   - `--bwlimit=40M` as a floor for bad nights
3. Keep the two logs apart. Today both write into `/var/log/backup.log`.

> The disk itself is fine. Its own test found no bad place.

This is the whole change to the timer:

```photo-copy.timer
[Timer]
# was: OnCalendar=*-*-* 01:00:00
OnCalendar=*-*-* 03:00:00
RandomizedDelaySec=10m
Persistent=true
```

Nothing is changed yet. Shall I?''';

/// The plan of a release: headings of three sizes and a table wider than a
/// phone.
const String releaseAnswer = '''
# Summer release

Four weeks, four parts. The date that cannot move is **12 June**: the stores stop reviewing for a week after it.

## 1. What goes in

- Offline notes, what most people ask for
- Shared lists
  - by link, for people without the app
  - with a name, for people who have it
- The new search
- ~~Drawing with a finger~~, moved to autumn

## 2. Who does what

| Part | Who | Days | Starts | Risk | Needs |
|---|---|---|---|---|---|
| Offline notes | Mira | 9 | 18 May | Two people change the same note | The new sync |
| Shared lists | Jon | 6 | 20 May | Links that never end | A page on the web |
| Search | Mira | 4 | 29 May | Slow on old phones | Nothing |
| Store texts | Ada | 2 | 3 June | Late pictures | All three parts |

## 3. What can go wrong

Offline notes are the risk: if two phones change one note, one of them loses. I would keep *both* versions and show a small mark, as [the paper on merging](https://example.org/merge) suggests.

> Better two notes than half a note.

### How we notice

The number to watch is `sync.conflicts` per 1,000 notes. Above 3 we stop and look.

## 4. The way back

Every part can be switched off without a new version:

```lib/flags.dart
class Flags {
  final bool offline, lists, search;
  const Flags({this.offline = false, this.lists = false, this.search = false});

  /// Reads them at start; without a connection the last ones count.
  static Future<Flags> read(Store store) async {
    final all = await store.fetch('flags') ?? store.last('flags');
    return Flags(offline: all['offline'], lists: all['lists']);
  }
}
```''';
