/// Normalize Markdown for stable round-trips.
String normalizeMarkdown(String markdown) {
  var normalized = markdown.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (normalized.isNotEmpty && !normalized.endsWith('\n')) {
    normalized = '$normalized\n';
  }
  return normalized;
}
