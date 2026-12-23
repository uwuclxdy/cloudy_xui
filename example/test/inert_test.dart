// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The source scans' code-only reader lexes Dart's literals as Dart does: an
// interpolation's expression is code, even when it holds quotes of its own,
// and a block comment nests, so neither ends early and lets literal text read
// as code.
import 'package:flutter_test/flutter_test.dart';

import 'helpers/inert.dart';

const _call = 'CloudySona(';

void main() {
  test('literal text after a quote inside an interpolation stays inert', () {
    for (final source in [
      r"""final s = '${"'"} CloudySona(';""",
      r"""final s = "${m['"']} CloudySona(";""",
      r"""final s = '${f('}')} CloudySona(';""",
      r"""final s = '${'${"'"}'} CloudySona(';""",
      r"""final s = '''${"'''"} CloudySona(''';""",
    ]) {
      expect(codeOnly(source), isNot(contains(_call)), reason: source);
    }
  });

  test('an interpolation expression and the code after the literal stay '
      'code', () {
    for (final source in [
      r"""final s = '${CloudySona()}';""",
      r"""final s = '${"'"}' + CloudySona();""",
      r"""final s = "${m['k']}"; CloudySona();""",
      r"""final s = '${{1: 2}[1]}'; CloudySona();""",
    ]) {
      expect(codeOnly(source), contains(_call), reason: source);
    }
  });

  test('a raw string and a plain interpolated name stay inert', () {
    for (final source in [
      r"""final s = r'${CloudySona(}';""",
      r"""final s = r"${CloudySona(}";""",
      r"""final s = '$x CloudySona(';""",
      r"""final s = 'it\'s ${x} CloudySona(';""",
    ]) {
      expect(codeOnly(source), isNot(contains(_call)), reason: source);
    }
  });

  test('a nested block comment stays inert to its outer close', () {
    expect(codeOnly('/* a /* b */ CloudySona( */'), isNot(contains(_call)));
    expect(codeOnly('/* a /* b */ c */ CloudySona();'), contains(_call));
  });
}
