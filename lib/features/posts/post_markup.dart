/// The Markdown dialect posts are written in.
///
/// Shared by the reader, the editor and the store, so that all three agree on
/// what is bold, what is an image, and which file it means.
library;

import 'package:markdown/markdown.dart' as md;

// ── Images ──────────────────────────────────────────────────────────────────

/// An image in the text of a post, written in Markdown or HTML.
class ImageMarkup {
  ImageMarkup._(this._match);

  final RegExpMatch _match;

  /// More forgiving than Markdown proper about spaces in the file name.
  static final _pattern = RegExp(
    // ![alt](<path>) or ![alt](path "title")
    r'!\[(?<alt>(?:[^\[\]\n]|\[[^\[\]\n]*\])*)\]\('
    r'[ \t]*(?:<(?<quoted>[^<>\n]+)>|(?<path>(?:[^()\n]|\([^()\n]*\))+?))'
    r"""(?:[ \t]+(?:"[^"\n]*"|'[^'\n]*'))?[ \t]*\)"""
    // <img src="path">, found in posts imported from an earlier blog
    r"""|<img\s[^>]*?src\s*=\s*(?:"(?<double>[^"]*)"|'(?<single>[^']*)'|(?<bare>[^"'\s>]+))[^>]*>""",
    caseSensitive: false,
  );

  /// The images in [text], in order.
  static Iterable<ImageMarkup> allIn(String text) =>
      _pattern.allMatches(text).map(ImageMarkup._);

  int get start => _match.start;
  int get end => _match.end;

  /// All of it, as written.
  String get source => _match[0]!;

  String get alt => _match.namedGroup('alt') ?? '';

  /// Which image it is, as written; see [resolveImage].
  String get reference => const [
    'quoted',
    'path',
    'double',
    'single',
    'bare',
  ].map(_match.namedGroup).nonNulls.first.trim();
}

/// Directory that post images live in.
const postImageDirectory = 'images/posts';

/// Turns the [reference] of an image in a post into a repository path or URL.
///
/// Imported posts point at their images in several ways (`/assets/a.jpg`,
/// `source/assets/a.jpg`, plain `a.jpg`), all of which now live in one place.
String resolveImage(String reference) {
  if (reference.startsWith(RegExp('https?://'))) return reference;
  final path = _decode(reference).replaceFirst(RegExp(r'^\.?/'), '');
  final isImported =
      !path.contains('/') || path.startsWith(RegExp('(?:source/)?assets/'));
  return isImported ? '$postImageDirectory/${path.split('/').last}' : path;
}

String _decode(String reference) {
  try {
    return Uri.decodeFull(reference);
  } on Object {
    // A literal % in the file name, or escapes in some other encoding.
    return reference;
  }
}

/// Every image [body] shows, resolved.
Set<String> imagesIn(String body) => {
  for (final image in ImageMarkup.allIn(body)) resolveImage(image.reference),
};

/// Whether [text] refers to the file at [path] in any way at all: as an image,
/// as a link, in a field of the frontmatter, or in an entry of a data file.
bool mentions(String text, String path) {
  final name = path.split('/').last;
  return {
    name,
    Uri.encodeFull(name),
    Uri.encodeComponent(name),
  }.any(text.contains);
}

// ── Inline styles ───────────────────────────────────────────────────────────

/// The styles that can be put on a stretch of text, by the marks around it.
///
/// Markdown proper decides whether `**` opens or closes from the characters
/// next to it, by rules that assume spaces between words. In Chinese text they
/// leave `**“你好”**她说` full of asterisks, so here any pair of marks counts.
enum InlineStyle {
  bold('**', 'strong', r'\*\*(?=\S)(.+?)(?<=\S)\*\*(?!\*)'),
  italic('*', 'em', r'(?<!\*)\*(?=[^\s*])([^*\n]+?)(?<=\S)\*(?!\*)'),
  strikethrough('~~', 'del', r'~~(?=\S)(.+?)(?<=\S)~~');

  const InlineStyle(this.mark, this._tag, this._pattern);

  /// What goes on either side of the text.
  final String mark;
  final String _tag;
  final String _pattern;

  /// Matches styled text; group 1 is what is between the marks.
  RegExp get pattern => _patterns[this]!;

  static final _patterns = {
    for (final style in values) style: RegExp(style._pattern),
  };
}

/// Teaches the Markdown renderer the lenient rules of [InlineStyle].
final inlineStyleSyntaxes = <md.InlineSyntax>[
  for (final style in InlineStyle.values) _InlineStyleSyntax(style),
];

class _InlineStyleSyntax extends md.InlineSyntax {
  _InlineStyleSyntax(this.style)
    : super(style._pattern, startCharacter: style.mark.codeUnitAt(0));

  final InlineStyle style;

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(
      md.Element(style._tag, parser.document.parseInline(match[1]!)),
    );
    return true;
  }
}

// ── Reading ─────────────────────────────────────────────────────────────────

final _wrapperTag = RegExp(r'</?div[^>]*>', caseSensitive: false);
final _anyTag = RegExp(r'</?[a-zA-Z][^>\n]*>');
final _link = RegExp(r'\[([^\]\n]*)\]\([^)\n]*\)');
final _marks = RegExp(
  r'^\s*(?:#{1,6}|>|[-*+]|\d+[.)])\s+|[*_`~]+|^-{3,}$',
  multiLine: true,
);

/// [body] ready to be rendered: the HTML of imported posts turned to Markdown,
/// images written the way any renderer understands, and every image that has a
/// line to itself in a paragraph of its own.
String normalise(String body) {
  final text = StringBuffer();
  var position = 0;
  for (final image in ImageMarkup.allIn(body)) {
    final path = resolveImage(image.reference);
    final address = path.startsWith('http')
        ? path.replaceAll(' ', '%20')
        : path.split('/').map(Uri.encodeComponent).join('/');
    text
      ..write(body.substring(position, image.start))
      ..write('![${image.alt}](<$address>)');
    position = image.end;
  }
  text.write(body.substring(position));
  return '$text'
      .replaceAll(_wrapperTag, '\n')
      .replaceAllMapped(_imageLine, (match) => '\n${match[0]}\n');
}

final _imageLine = RegExp(
  r'^[ \t]*(?:!\[.*\]\(<[^>\n]*>\)[ \t]*)+$',
  multiLine: true,
);

/// Length of [body] the way Chinese writers count it: one for each Chinese
/// character, and one for each word or number in any other script.
int countWords(String body) {
  final text = body
      .replaceAll(ImageMarkup._pattern, ' ')
      .replaceAll(_anyTag, ' ')
      .replaceAllMapped(_link, (match) => match[1]!)
      .replaceAll(_marks, '');
  return _word.allMatches(text).length;
}

final _word = RegExp(
  r'\p{Script=Han}|(?:(?!\p{Script=Han})[\p{L}\p{N}])+',
  unicode: true,
);
