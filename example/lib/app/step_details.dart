// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The kinds of step the agent takes, and what each shows when it is opened: a
// file, a command over its output, a change.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// [command] over what it wrote.
Widget commandLog(String command, String output) => CloudyLogView(
  text: output,
  head: CloudyCodeHead(fileName: command),
  whole: true,
);

/// It read [file].
CloudyStep readStep(String words, String file, String code) => CloudyStep(
  id: Object(),
  kind: CloudyStepKind.read,
  words: words,
  file: file,
  details: (_) => CloudyCodeBlock(
    code: code,
    fileName: file,
    firstLine: 1,
    onCopy: () => Clipboard.setData(ClipboardData(text: code)),
  ),
);

/// It ran [command], which wrote [output].
CloudyStep shellStep(
  String words,
  String command,
  String output, {
  bool failed = false,
}) => CloudyStep(
  id: Object(),
  kind: CloudyStepKind.command,
  words: words,
  state: failed ? CloudyStepState.failed : CloudyStepState.done,
  details: (_) => commandLog(command, output),
);

/// It has run [command] for [seconds] by now.
CloudyStep runningStep(String words, String command, {required int seconds}) =>
    CloudyStep(
      id: Object(),
      kind: CloudyStepKind.command,
      words: words,
      state: CloudyStepState.running,
      since: DateTime.now().subtract(Duration(seconds: seconds)),
      details: (_) => CloudyExactText(command),
    );

/// It made [change] in [file].
CloudyStep changeStep(String words, String file, CloudyDiff change) =>
    CloudyStep(
      id: Object(),
      kind: CloudyStepKind.change,
      words: words,
      file: file,
      added: change.added,
      removed: change.removed,
      // The step's own words name the file.
      details: (_) => CloudyDiffView(change, language: file.split('.').last),
    );

/// The log of [count] tests that all pass.
String testLog(int count) => [
  '> web-shop@4.2.0 test',
  '> vitest run login',
  for (var i = 1; i <= count; i++) '  ok  logs in with a code, case $i (4 ms)',
  '',
  '  $count passed',
].join('\n');

/// The file that sets the cookie.
const String sessionCode = '''
import { sign } from './sign';
import { cookieOptions } from '../config';

export function login(res, user) {
  res.cookie('sid', sign(user), cookieOptions);
}''';

/// What was changed in it.
final CloudyDiff sessionChange = CloudyDiff.between(sessionCode, '''
import { sign } from './sign';
import { cookieOptions } from '../config';

export function login(res, user) {
  res.clearCookie('sid', { path: '/checkout' });
  res.cookie('sid', sign(user), cookieOptions);
}''');

const String _middleware = '''
export function session(req, res, next) {
  const sid = req.cookies.sid;
  req.user = sid ? read(sid) : null;
  next();
}''';

/// What clears the old cookie of those who are logged in.
final CloudyDiff middlewareChange = CloudyDiff.between(_middleware, '''
export function session(req, res, next) {
  const all = cookiesNamed(req, 'sid');
  if (all.length > 1) res.clearCookie('sid', { path: '/checkout' });
  req.user = all.length ? read(newest(all)) : null;
  next();
}''');

/// The notes app's move to another Flutter.
final CloudyDiff pubspecChange = CloudyDiff.between(
  '''
environment:
  sdk: ^3.12.0
dependencies:
  icons_font: ^2.1.0''',
  '''
environment:
  sdk: ^3.14.0
dependencies:
  icons_font: ^3.0.0''',
);

/// The parser without tests.
const String priceCode = '''
int? cents(String text) {
  final match = RegExp(r'(\\d+)[.,](\\d{2})').firstMatch(text);
  if (match == null) return null;
  return int.parse(match[1]!) * 100 + int.parse(match[2]!);
}''';

/// Its first tests.
final CloudyDiff testsChange = CloudyDiff.between('', '''
void main() {
  test('reads a price with a comma', () {
    expect(cents('12,50 EUR'), 1250);
  });
}''');

/// How the docs are put on the server.
const String deployNotes = '''
Build first, then copy dist/ to docs@web.
Nothing on the server is edited by hand.''';

/// What the docs' build wrote.
const String buildLog = '''
> docs-site@1.8.0 build
> astro build
14:02:11 214 pages built in 9.31s
14:02:11 no broken links''';

/// What the copy of ten photos wrote.
const String copyLog = '''
copied 10 of 10
largest: lamp-brass.jpg, 1.8 MB
no name taken twice''';

/// Where the notes app's build stopped.
const String fontLog = '''
Running Gradle task 'assembleRelease'...
Unable to find "IconsFont-Regular.ttf" in the package.
Target aot_android_asset_bundle failed
BUILD FAILED in 41s''';

/// What runs at night.
const String timers = '''
01:00  photo-copy.timer
01:30  backup.timer''';

/// What the disk says of itself.
const String diskLog = '''
No errors logged
Temperature: 38 C''';

/// What the release starts from.
const String roadmap = '''
# Roadmap
- offline notes
- shared lists
- search''';
