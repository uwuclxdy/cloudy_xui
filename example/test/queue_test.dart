// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Messages sent while the agent is at work: it hears all of them at once when
// it is through, and none is lost or sent twice when they do not get through.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:cloudy_xui_example/app/uploads.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> until(WidgetTester tester, bool Function() there) async {
    for (var i = 0; i < 600 && !there(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(there(), isTrue);
  }

  // What is waited for, sent or not, in the order of the chat.
  List<(String, CloudyMessageState)> since(Session session, Asked first) => [
    for (final said in session.said.all.skipWhile((said) => said != first))
      if (said case Asked(:final text, :final state)) (text, state),
  ];

  testWidgets('what waited is heard together and gets one answer', (
    tester,
  ) async {
    final studio = Studio();
    final session = studio.session('images');
    studio.stop(session);
    final file = Upload('trace.txt', 0.05);
    final [one, two, three] = [
      Asked('One'),
      Asked('Two', files: [file]),
      Asked('Three'),
    ];
    studio.send(session, one);
    await tester.pump(const Duration(seconds: 2));
    studio
      ..send(session, two)
      ..send(session, three);
    await until(tester, () => two.state != CloudyMessageState.queued);
    expect(since(session, one), [
      ('One', CloudyMessageState.sent),
      ('Two', CloudyMessageState.sending),
      ('Three', CloudyMessageState.sending),
    ]);
    // Where they stand when the chat is opened again.
    expect(
      [two.heardAfter, three.heardAfter],
      [session.said.all.whereType<Told>().last.id, two.id],
    );
    expect(two.files, [file]);
    final before = session.said.all.length;
    await until(tester, () => session.said.last is Question);
    expect(session.said.all.skip(before).map((said) => said.runtimeType), [
      Did,
      Question,
    ], reason: 'one answer');
    expect(three.state, CloudyMessageState.sent);
    studio.dispose();
  });

  testWidgets('with the connection gone each that waited stays in the chat '
      'once, with its files, and goes out again', (tester) async {
    final studio = Studio();
    final session = studio.session('images');
    studio.stop(session);
    final file = Upload('trace.txt', 0.05);
    final [one, two, three] = [
      Asked('One'),
      Asked('Two', files: [file]),
      Asked('Three'),
    ];
    studio.send(session, one);
    await tester.pump(const Duration(seconds: 2));
    studio
      ..send(session, two)
      ..send(session, three)
      ..online.value = false;
    await until(tester, () => !session.answering.value);
    expect(since(session, one), [
      ('One', CloudyMessageState.sent),
      ('Two', CloudyMessageState.failed),
      ('Three', CloudyMessageState.failed),
    ]);
    expect(two.files, [file]);
    expect(session.box.text.text, isEmpty);
    expect(session.answering.value, isFalse);

    studio
      ..online.value = true
      ..sendAgain(session, two)
      ..sendAgain(session, three);
    await until(tester, () => session.said.last is Question);
    // The second waits for the answer to the first.
    expect(since(session, one), [
      ('One', CloudyMessageState.sent),
      ('Two', CloudyMessageState.sent),
      ('Three', CloudyMessageState.queued),
    ]);
    studio.dispose();
  });
}
