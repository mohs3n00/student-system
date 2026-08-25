import 'package:flutter/material.dart';

/// Controlled, subtle elevations for modern clean cards.
abstract class AppShadows {
  /// Minimal elevation for subtle resting cards
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color.fromRGBO(15, 23, 42, 0.04),
      blurRadius: 6.0,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color.fromRGBO(15, 23, 42, 0.02),
      blurRadius: 2.0,
      offset: Offset(0, 1),
    ),
  ];

  /// Elevated shadow for modals and floating controls
  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color.fromRGBO(15, 23, 42, 0.08),
      blurRadius: 16.0,
      offset: Offset(0, 6),
    ),
    BoxShadow(
      color: Color.fromRGBO(15, 23, 42, 0.04),
      blurRadius: 4.0,
      offset: Offset(0, 2),
    ),
  ];

  /// Accent glow for active button / QR scanner corners
  static const List<BoxShadow> primaryGlow = [
    BoxShadow(
      color: Color.fromRGBO(16, 185, 129, 0.25),
      blurRadius: 12.0,
      offset: Offset(0, 4),
    ),
  ];
}
