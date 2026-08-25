import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Arabic-first typography hierarchy for Hodori.
abstract class AppTypography {
  // Font Family Fallbacks
  static const String arabicFontFamily = 'Cairo';

  static TextStyle _baseStyle({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double height = 1.4,
    double? letterSpacing,
  }) {
    try {
      return GoogleFonts.cairo(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    } catch (_) {
      return TextStyle(
        fontFamily: arabicFontFamily,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
  }

  /// Display headline (24sp, Bold)
  static TextStyle get display => _baseStyle(
        fontSize: 24.0,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.3,
      );

  /// Page Title (18sp, Bold)
  static TextStyle get pageTitle => _baseStyle(
        fontSize: 18.0,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        height: 1.35,
      );

  /// Section Title (16sp, SemiBold)
  static TextStyle get sectionTitle => _baseStyle(
        fontSize: 16.0,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        height: 1.4,
      );

  /// Card Title (14sp, SemiBold)
  static TextStyle get cardTitle => _baseStyle(
        fontSize: 14.0,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        height: 1.4,
      );

  /// Body (13sp, Regular)
  static TextStyle get body => _baseStyle(
        fontSize: 13.0,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
        height: 1.5,
      );

  /// Secondary Body / Subtitle (12sp, Medium)
  static TextStyle get secondary => _baseStyle(
        fontSize: 12.0,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
        height: 1.4,
      );

  /// Caption / Small helper (10sp, Medium)
  static TextStyle get caption => _baseStyle(
        fontSize: 10.0,
        fontWeight: FontWeight.w500,
        color: AppColors.textMuted,
        height: 1.3,
      );

  /// Numeric metric large (20sp, Bold)
  static TextStyle get metricLarge => _baseStyle(
        fontSize: 20.0,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.2,
      );

  /// Numeric metric medium (18sp, Bold)
  static TextStyle get metricMedium => _baseStyle(
        fontSize: 18.0,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        height: 1.2,
      );

  /// Button Text (15sp, SemiBold)
  static TextStyle get button => _baseStyle(
        fontSize: 15.0,
        fontWeight: FontWeight.w700,
        color: Colors.white,
        height: 1.2,
      );

  /// Badge / Tag Text (12sp, SemiBold)
  static TextStyle get badge => _baseStyle(
        fontSize: 12.0,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        height: 1.2,
      );
}
