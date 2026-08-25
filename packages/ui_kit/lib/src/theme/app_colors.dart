import 'package:flutter/material.dart';

/// Centralized color palette for the Hodori design system.
///
/// Follows the official Hodori brand identity:
/// Clean emerald accent (#10B981) paired with slate neutrals (#0F172A, #64748B, #F8FAFC)
/// and restrained semantic tints.
abstract class AppColors {
  // ── Brand Accents ─────────────────────────────────────────────────────────
  /// Primary brand green accent (#10B981)
  static const Color primary = Color(0xFF10B981);
  /// Darker primary for hover/active pressed states (#059669)
  static const Color primaryDark = Color(0xFF059669);
  /// Subtle tint for chips, icons, and badge backgrounds (#ECFDF5)
  static const Color primaryLight = Color(0xFFECFDF5);
  /// Primary border outline tint (#A7F3D0)
  static const Color primaryBorder = Color(0xFFA7F3D0);

  // ── Neutrals & Surfaces ───────────────────────────────────────────────────
  /// Main background color for the application (#F8FAFC - Slate 50)
  static const Color background = Color(0xFFF8FAFC);
  /// Clean card and modal surface (#FFFFFF)
  static const Color surface = Color(0xFFFFFFFF);
  /// Slightly elevated / grouped surface (#F1F5F9 - Slate 100)
  static const Color surfaceMuted = Color(0xFFF1F5F9);

  // ── Typography Colors ─────────────────────────────────────────────────────
  /// Primary high-contrast text (#0F172A - Slate 900)
  static const Color textPrimary = Color(0xFF0F172A);
  /// Secondary label and description text (#475569 - Slate 600)
  static const Color textSecondary = Color(0xFF475569);
  /// Muted / placeholder text (#94A3B8 - Slate 400)
  static const Color textMuted = Color(0xFF94A3B8);

  // ── Borders & Dividers ────────────────────────────────────────────────────
  /// Default subtle border (#E2E8F0 - Slate 200)
  static const Color border = Color(0xFFE2E8F0);
  /// Stronger border for focused / selected items (#CBD5E1 - Slate 300)
  static const Color borderStrong = Color(0xFFCBD5E1);

  // ── Semantic Status Colors ────────────────────────────────────────────────
  // Success (Present / Active / Paid)
  static const Color success = Color(0xFF10B981);
  static const Color successBackground = Color(0xFFECFDF5);
  static const Color successBorder = Color(0xFFA7F3D0);
  static const Color successText = Color(0xFF047857);

  // Warning (Due / Pending / Grace)
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningBackground = Color(0xFFFFFBEB);
  static const Color warningBorder = Color(0xFFFDE68A);
  static const Color warningText = Color(0xFFB45309);

  // Error / Danger (Absent / Overdue / Inactive)
  static const Color error = Color(0xFFEF4444);
  static const Color errorBackground = Color(0xFFFEF2F2);
  static const Color errorBorder = Color(0xFFFECACA);
  static const Color errorText = Color(0xFFB91C1C);

  // Info / General
  static const Color info = Color(0xFF3B82F6);
  static const Color infoBackground = Color(0xFFEFF6FF);
  static const Color infoBorder = Color(0xFFBFDBFE);
  static const Color infoText = Color(0xFF1D4ED8);
}
