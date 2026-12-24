/// [value] as trimmed text, or null when there is nothing in it.
String? textOrNull(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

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
