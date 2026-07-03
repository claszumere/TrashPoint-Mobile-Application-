import 'package:flutter/material.dart';

/// Defines the color scheme used across the TrashPoint app.
/// You can reuse these values throughout the UI for consistency.
class AppColors {
  // Core brand colors
  static const Color primary = Color(0xFF2E8B57); // Eco Green
  static const Color secondary = Color(0xFF1D3557); // Deep Blue
  static const Color accent = Color(0xFF457B9D); // Muted Blue Accent
  static const Color background = Color(0xFFF7F7F7);
  static const Color error = Color(0xFFE63946); // Red Warning

  // Text colors
  static const Color textPrimary = Colors.black87;
  static const Color textSecondary = Colors.black54;
  static const Color textLight = Colors.white70;

  // Status colors
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFA726);
  static const Color danger = Color(0xFFE53935);

  // Neutral grayscale palette
  static const Color grayLight = Color(0xFFE0E0E0);
  static const Color grayMedium = Color(0xFFBDBDBD);
  static const Color grayDark = Color(0xFF616161);

  // Miscellaneous
  static const Color cardBackground = Colors.white;
  static const Color divider = Color(0xFFEEEEEE);
}