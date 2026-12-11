import 'package:flutter/material.dart';

/// Wiremit's brand (green #17CF17, ink #022731, cream #FAF8F5 from
/// wiremit.com), arranged as a dark theme: deep ink surfaces, cream text
/// and Wiremit green as the light that draws the eye.
class WiremitColors {
  // Brand
  static const green = Color(0xFF17CF17);
  static const mint = Color(0xFF8CF59A); // light green for key numbers on dark
  static const ink = Color(0xFF022731); // text on green
  static const cream = Color(0xFFFAF8F5);

  // Dark theme surfaces, all shades of Wiremit ink
  static const bg = Color(0xFF01161C); // page
  static const surface = Color(0xFF072F39); // cards
  static const surfaceHigh = Color(0xFF0C3C48); // panels, bars, sheets
  static const text = cream; // main text
  static const muted = Color(0xFFA9C1C5); // secondary text, light enough to read on dark
  static const line = Color(0x24FFFFFF); // white at 14%: borders

  static const greenTint = Color(0x2617CF17); // green at 15%

  // Secondary buttons: white with ink icons and text, so they stand out on the dark page.
  static const button = Color(0xFFFFFFFF);

  // Status colours, brightened to read well on dark
  static const pending = Color(0xFFF7C266);
  static const failed = Color(0xFFFF8A8A);
  static const cancelled = Color(0xFFB8C7CA);
}

/// From this window width up, the home screen shows two columns.
const double wideLayoutWidth = 900;

/// Content is never wider than this on a single-column screen.
const double maxContentWidth = 560;

/// Side padding that keeps a single column centred and at most
/// [maxContentWidth] wide, with at least 20 px either side on phones.
double sidePadding(double width) => width > maxContentWidth + 40 ? (width - maxContentWidth) / 2 : 20;

/// Soft shadow under raised cards.
const List<BoxShadow> wiremitShadow = [
  BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14)),
];

/// A green glow for the main card and panels.
const List<BoxShadow> greenGlow = [
  BoxShadow(color: Color(0x4017CF17), blurRadius: 36, offset: Offset(0, 12)),
];

/// The account card: Wiremit green fading into deep teal.
const LinearGradient cardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF17CF17), Color(0xFF0A8F6C), Color(0xFF044A55)],
  stops: [0, 0.55, 1],
);

/// Small spaced-out uppercase label above headings ("eyebrow" text).
const TextStyle eyebrowStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  letterSpacing: 2,
  color: WiremitColors.muted,
);

/// Digits of equal width, so amounts line up and don't jitter while counting.
const List<FontFeature> tabular = [FontFeature.tabularFigures()];

/// The app's font, bundled in mobile/fonts.
const String wiremitFont = 'PlusJakartaSans';

ThemeData wiremitTheme() => ThemeData(
      brightness: Brightness.dark,
      fontFamily: wiremitFont,
      colorScheme: ColorScheme.fromSeed(
        seedColor: WiremitColors.green,
        brightness: Brightness.dark,
        primary: WiremitColors.green,
        onPrimary: WiremitColors.ink,
        surface: WiremitColors.surface,
        onSurface: WiremitColors.text,
      ),
      scaffoldBackgroundColor: WiremitColors.bg,
    );
