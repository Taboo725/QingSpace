import 'package:flutter/material.dart';

/// The colour themes to choose from.
///
/// The choice is stored by position: only ever append to this list.
enum Palette {
  classic(Color(0xFF2B2B2B), Color(0xFF9E9E9E), Color(0xFFF5F5F5)),
  forest(Color(0xFF558B2F), Color(0xFFAED581), Color(0xFFF1F8E9)),
  sunset(Color(0xFFBF360C), Color(0xFFFFCC80), Color(0xFFFFF3E0)),
  lavender(Color(0xFF5E35B1), Color(0xFFB39DDB), Color(0xFFEDE7F6)),
  cyan(Color(0xFF006064), Color(0xFF4DD0E1), Color(0xFFE0F7FA)),
  sakura(Color(0xFFE91E63), Color(0xFFF48FB1), Color(0xFFFCE4EC));

  const Palette(this.primary, this.accent, this.tint);

  final Color primary;
  final Color accent;

  /// A very light accent, for selected and highlighted backgrounds.
  final Color tint;
}
