/// Comments and string literals: a `//` or `/* */` comment, and a single,
/// double or triple quoted string, raw or not.
final RegExp inert = RegExp(
  r"//[^\n]*|/\*[\s\S]*?\*/|r?'''[\s\S]*?'''|r?"
  r'"""[\s\S]*?"""|'
  r"r'[^'\n]*'|r"
  r'"[^"\n]*"|'
  r"'(?:\\.|[^'\\\n])*'|"
  r'"(?:\\.|[^"\\\n])*"',
);

/// [source] with its comments and string literals blanked, so a scan reads
/// code only.
String codeOnly(String source) => source.replaceAll(inert, ' ');
