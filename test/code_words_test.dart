// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What finds the colours of code owes its reader: a sign that means two things
// never turns the rest of a file into a quote, a language it does not know is
// plain, and no text, however it is made, holds a page up.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';

/// [code] with every stretch in brackets behind the first letter of its kind.
String _drawn(String code, {String? language, String? fileName}) {
  final out = StringBuffer();
  var at = 0;
  for (final mark in cloudyCodeMarks(
    code,
    language: language,
    fileName: fileName,
  )) {
    out
      ..write(code.substring(at, mark.start))
      ..write('${mark.kind.name[0]}[${code.substring(mark.start, mark.end)}]');
    at = mark.end;
  }
  out.write(code.substring(at));
  return out.toString();
}

void main() {
  test('a sign that means two things is read by what stands round it', () {
    for (final (file, code, expected) in [
      // An apostrophe in a comment, in a page's words, in no quote at all.
      ('a.dart', "f(); // don't\nx = 'a';", "f(); c[// don't]\nx = s['a'];"),
      (
        'a.tsx',
        "return <b on={1}>don't {x} if</b>;",
        "k[return] <k[b] on={n[1]}>don't {x} if</k[b]>;",
      ),
      ('a.js', "it's a page, isn't it", "it's a page, isn't it"),
      ('a.js', "const a = 'no\nlet b;", "k[const] a = 'no\nk[let] b;"),
      // A slash that divides, and one that starts a pattern.
      (
        'a.ts',
        "x = a / b / c; y = /['\"]/g.test(z);",
        "x = a / b / c; y = s[/['\"]/g].test(z);",
      ),
      // Words of the language where they are names.
      (
        'a.js',
        'p.catch(e); o = {delete: 1};',
        'p.catch(e); o = {delete: n[1]};',
      ),
      // Code in a quote, and a quote in that.
      ('a.dart', r"'a ${b['c']} d'", r"s['a ]${b[s['c']]}s[ d']"),
      (
        'a.rs',
        "fn f<'a>(x: &'a str) {'x'}",
        "k[fn] f<'a>(x: &'a str) {s['x']}",
      ),
      (
        'a.cpp',
        r"int n = 1'000; char c = '\'';",
        r"k[int] n = n[1'000]; k[char] c = s['\''];",
      ),
      (
        'a.sh',
        "echo done if; cat <<'E'\nit's # no\nE\nexit 1 # x",
        "echo done if; cat <<'E'\ns[it's # no]\nE\nk[exit] n[1] c[# x]",
      ),
      (
        'a.yaml',
        "a: http://b/#c # d\nrun: |\n  it's # no\nn: 5",
        "k[a]: http://b/#c c[# d]\nk[run]: |\ns[  it's # no]\nk[n]: n[5]",
      ),
      ('a.json', '{"a": "b"}', '{k["a"]: s["b"]}'),
      ('a.py', "s = '''it's\nx'''", "s = s['''it's\nx''']"),
    ]) {
      expect(_drawn(code, fileName: file), expected, reason: file);
    }
    expect(_drawn('if x', language: 'Bash'), 'k[if] x');
    // Plain: another language, none, and a name that only looks like one.
    for (final file in ['a.hs', 'dart', null]) {
      expect(_drawn("if 'a' // b", fileName: file), "if 'a' // b");
    }
  });

  test('no text takes long, whatever nothing in it ends', () {
    for (final (file, part) in [
      ('a.dart', r"'${"),
      ('a.tsx', '<a b={<a c={ % '),
      ('a.js', '/ ['),
      ('a.py', 'f"{'),
    ]) {
      final code = [
        for (var i = 0; i < 20; i++) part * (4000 ~/ part.length),
        part * (40000 ~/ part.length),
      ].join('\n');
      final watch = Stopwatch()..start();
      final marks = cloudyCodeMarks(code, fileName: file);
      // Read again and again it would take minutes.
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)), reason: file);
      var at = 0;
      for (final mark in marks) {
        expect(mark.start, greaterThanOrEqualTo(at));
        expect(mark.end, inInclusiveRange(mark.start + 1, code.length));
        at = mark.end;
      }
    }
  });
}
