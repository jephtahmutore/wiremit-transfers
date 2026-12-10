import 'package:flutter/material.dart';

/// Wiremit's brand colours, as used on wiremit.com.
class WiremitColors {
  static const green = Color(0xFF17CF17); // buttons, highlights, PAID
  static const ink = Color(0xFF022731); // text and the header bar
  static const cream = Color(0xFFFAF8F5); // page background
  static const line = Color(0xFFD7DBDA); // borders
  static const pending = Color(0xFFB7791F);
  static const failed = Color(0xFFC53030);
  static const cancelled = Color(0xFF6B7C80);
}

/// Wiremit's buttons: green with ink text and square corners.
final ButtonStyle wiremitButton = FilledButton.styleFrom(
  backgroundColor: WiremitColors.green,
  foregroundColor: WiremitColors.ink,
  shape: const RoundedRectangleBorder(),
  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
  textStyle: const TextStyle(fontWeight: FontWeight.w600),
);

/// Wiremit's cards and inputs: white with a light border and 16px corners.
final RoundedRectangleBorder wiremitCardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(16),
  side: const BorderSide(color: WiremitColors.line),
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

/// The dark header bar used on both screens.
AppBar wiremitAppBar(String title) => AppBar(
      backgroundColor: WiremitColors.ink,
      foregroundColor: Colors.white,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
