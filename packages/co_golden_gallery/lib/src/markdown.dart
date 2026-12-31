/// Plain text safe inside Markdown prose and lists. Underscores stay as they
/// are: CommonMark never opens emphasis inside a word such as `coui_flutter`,
/// and every line starts with a list marker, so `#` cannot start a heading.
String markdownText(String value) => value
    .replaceAll(RegExp(r'[\r\n]+'), ' ')
    .replaceAll(r'\', r'\\')
    .replaceAllMapped(RegExp(r'[`*\[\]|]'), (match) => '\\${match[0]}')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// An inline code span that survives backticks in [value].
String markdownCode(String value) {
  final text = value.replaceAll(RegExp(r'[\r\n]+'), ' ');
  if (!text.contains('`')) return '`$text`';
  return '`` $text ``';
}
