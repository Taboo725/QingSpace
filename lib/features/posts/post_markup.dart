/// The Markdown dialect posts are written in.
///
/// Shared by the reader, the editor and the store, so that all three agree on
/// what is bold, what is an image, and which file it means.
library;

import 'package:markdown/markdown.dart' as md;

import '../../core/utils/strings.dart';

// ── Images ──────────────────────────────────────────────────────────────────

/// Directory that post images live in.
const postImageDirectory = 'images/posts';

/// An image in the text of a post: `![caption](/images/posts/a.jpg)`.
class ImageMarkup {
  ImageMarkup._(this._match);

  final RegExpMatch _match;

  static final _pattern = RegExp(r'!\[([^\[\]\n]*)\]\(([^\s()]+)\)');

  /// The images in [text], in order.
  static Iterable<ImageMarkup> allIn(String text) =>
      _pattern.allMatches(text).map(ImageMarkup._);

  int get start => _match.start;
  int get end => _match.end;

  String get alt => _match[1]!;

  /// Which image it is, as written.
  String get reference => _match[2]!;

  /// The repository path of the image, or its URL if it is on another website.
  String get path => pathOf(reference);

  /// See [path]. References are encoded like any address on the web.
  static String pathOf(String reference) {
    if (isUrl(reference)) return reference;
    try {
      return repoPath(Uri.decodeFull(reference));
    } on Object {
      return repoPath(reference); // a literal % in the file name
    }
  }
}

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

final _link = RegExp(r'\[([^\]\n]*)\]\([^)\n]*\)');
final _marks = RegExp(
  r'^\s*(?:#{1,6}|>|[-*+]|\d+[.)])\s+|[*_`~]+|^-{3,}$',
  multiLine: true,
);

/// [body] with every image that has a line to itself in a paragraph of its own.
/// The renderer would otherwise set it like a word in the text around it.
String separateImages(String body) =>
    body.replaceAllMapped(_imageLine, (match) => '\n${match[0]}\n');

final _imageLine = RegExp(
  '^[ \\t]*(?:${ImageMarkup._pattern.pattern}[ \\t]*)+\$',
  multiLine: true,
);

/// Length of [body] the way Chinese writers count it: one for each Chinese
/// character, and one for each word or number in any other script.
int countWords(String body) {
  final text = body
      .replaceAll(ImageMarkup._pattern, ' ')
      .replaceAllMapped(_link, (match) => match[1]!)
      .replaceAll(_marks, '');
  return _word.allMatches(text).length;
}

final _word = RegExp(
  r'\p{Script=Han}|(?:(?!\p{Script=Han})[\p{L}\p{N}])+',
  unicode: true,
);
