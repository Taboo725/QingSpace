import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../core/theme/app_theme.dart';

/// How posts are typeset.
///
/// The editor styles text with the same values the reader renders with, so
/// that writing a post looks like reading it.
@immutable
class PostTypography {
  PostTypography.of(BuildContext context) : _colors = context.colors;

  final ColorScheme _colors;

  late final body = TextStyle(
    fontSize: 17,
    height: 1.8,
    color: _colors.onSurface,
  );

  TextStyle heading(int level) => TextStyle(
    fontSize: switch (level) {
      1 => 26,
      2 => 23,
      3 => 20,
      _ => 18,
    },
    height: 1.6,
    fontWeight: .w700,
    color: _colors.onSurface,
  );

  late final quote = TextStyle(color: _colors.onSurfaceVariant);

  late final code = TextStyle(
    fontFamily: 'monospace',
    fontSize: 15,
    backgroundColor: _colors.surfaceContainerHigh,
  );

  late final link = TextStyle(
    color: _colors.primary,
    decoration: .underline,
    decorationColor: _colors.primary.withValues(alpha: 0.4),
  );

  /// Bullets, numbers and other marks that stay visible beside the text.
  late final bullet = TextStyle(color: _colors.primary, fontWeight: .w700);

  /// Syntax that is only there to be edited.
  late final syntax = TextStyle(color: _colors.outline, fontWeight: .w400);

  late final styleSheet = MarkdownStyleSheet(
    p: body,
    h1: heading(1),
    h2: heading(2),
    h3: heading(3),
    h4: heading(4),
    h5: heading(5),
    h6: heading(6),
    a: link,
    code: code,
    listBullet: body.merge(bullet),
    blockSpacing: 18,
    blockquote: body.merge(quote),
    blockquotePadding: const .fromLTRB(20, 4, 12, 4),
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: _colors.primary, width: 3)),
    ),
    codeblockPadding: const .all(16),
    codeblockDecoration: BoxDecoration(
      color: _colors.surfaceContainerLow,
      borderRadius: .circular(12),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: _colors.outlineVariant.withValues(alpha: 0.6)),
      ),
    ),
  );
}

/// A picture in a post together with its caption.
class PostFigure extends StatelessWidget {
  const PostFigure({super.key, required this.image, this.caption = ''});

  final Widget image;
  final String caption;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        ClipRRect(
          borderRadius: .circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 520),
            child: image,
          ),
        ),
        if (caption.isNotEmpty)
          Text(caption, textAlign: .center, style: context.texts.bodySmall),
      ],
    ),
  );
}
