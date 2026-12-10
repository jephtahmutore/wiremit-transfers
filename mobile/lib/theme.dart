import 'package:flutter/material.dart';

/// Wiremit's brand, as used on wiremit.com.
class WiremitColors {
  static const green = Color(0xFF17CF17); // primary buttons, highlights
  static const ink = Color(0xFF022731); // text, dark panels
  static const cream = Color(0xFFFAF8F5); // page background ("canvas")
  static const line = Color(0x24022731); // ink at 14%: card and button borders
  static const muted = Color(0xFF5A6E73); // secondary text
  static const greenTint = Color(0x1F17CF17); // green at 12%: selected and PAID backgrounds
  static const pending = Color(0xFFB7791F);
  static const failed = Color(0xFFC53030);
  static const cancelled = Color(0xFF6B7C80);
}

/// Soft ink shadow under raised cards, like the site's panels.
const List<BoxShadow> wiremitShadow = [
  BoxShadow(color: Color(0x1A022731), blurRadius: 30, offset: Offset(0, 12)),
];

/// Small spaced-out uppercase label above headings ("eyebrow" text).
const TextStyle eyebrowStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  letterSpacing: 2,
  color: WiremitColors.muted,
);

ThemeData wiremitTheme() => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: WiremitColors.green,
        primary: WiremitColors.green,
        onPrimary: WiremitColors.ink,
        secondary: WiremitColors.ink,
        onSecondary: Colors.white,
      ),
      scaffoldBackgroundColor: WiremitColors.cream,
    );
