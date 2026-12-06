import 'package:flutter/material.dart';

/// Moon Ridge brand palette. Every screen reads colours from here so a
/// brand change is a one-file edit.
abstract final class AppColors {
  /// Primary text and dark buttons.
  static const espresso = Color(0xFF2D2926);

  /// Accent: links, selected states, prices.
  static const turquoise = Color(0xFF559C99);

  /// Warm off-white page background.
  static const surface = Color(0xFFFAF8F5);

  /// Near-black used by the navigation bar.
  static const ink = Color(0xFF1C1917);

  /// Selected tab in the navigation bar.
  static const gold = Color(0xFFD4A843);

  /// Warm hairline border.
  static const border = Color(0xFFE4DED1);

  /// Cool hairline border used on white cards.
  static const borderCool = Color(0xFFE8E5E1);

  /// Tinted banner background.
  static const banner = Color(0xFFF4F1EA);

  /// Soft beige fill.
  static const beige = Color(0xFFE8E4DA);
}
