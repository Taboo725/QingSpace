/// [value] as trimmed text, or null when there is nothing in it.
String? textOrNull(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

/// Whether [reference] is an address on the web, not a path in the repository.
bool isUrl(String reference) => reference.startsWith(RegExp('https?://'));

/// The repository path that a content file refers to as [reference]: some are
/// written with a slash in front, the way web pages do.
String repoPath(String reference) =>
    reference.startsWith('/') ? reference.substring(1) : reference;

/// [text] without empty lines at the start and white space at the end.
///
/// Unlike [String.trim], this leaves the first line indented if it was: Chinese
/// paragraphs traditionally start with two full-width spaces.
String trimBlankLines(String text) =>
    text.replaceFirst(RegExp(r'^(?:[ \t]*\r?\n)+'), '').trimRight();

/// The items in [text], however the user happened to separate them.
List<String> splitList(String text) => [
  for (final item in text.split(RegExp('[,，、;；]'))) ?textOrNull(item),
];
