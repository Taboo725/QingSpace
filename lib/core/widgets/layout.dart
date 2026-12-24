import 'package:flutter/material.dart';

/// Windows narrower than this are laid out like a phone.
const compactWidth = 600.0;

/// Text columns and forms never grow wider than this.
const contentWidth = 800.0;

extension WindowSize on BuildContext {
  bool get isCompact => MediaQuery.sizeOf(this).width < compactWidth;
}

/// Centres [child] in a column that stays comfortable to read on any window.
class ContentColumn extends StatelessWidget {
  const ContentColumn({
    super.key,
    this.maxWidth = contentWidth,
    required this.child,
  });

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: .topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
