import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum LogoVariant {
  /// Mark only (compact icon emblem)
  markOnly,
  /// Full horizontal logo with brand text
  withTitle,
  /// Centered banner/stacked logo with title & subtitle
  stacked,
}

/// Official Hodori brand logo component.
class HodoriLogo extends StatelessWidget {
  const HodoriLogo({
    super.key,
    this.size = 56.0,
    this.variant = LogoVariant.markOnly,
    this.title = 'حُضوري',
    this.subtitle = 'بوابة ولي الأمر',
  });

  final double size;
  final LogoVariant variant;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    Widget buildMark() {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(size * 0.25),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(15, 23, 42, 0.04),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/branding/hodori_logo.png',
          fit: BoxFit.cover,
        ),
      );
    }

    switch (variant) {
      case LogoVariant.markOnly:
        return buildMark();

      case LogoVariant.withTitle:
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            buildMark(),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTypography.cardTitle.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.caption,
                ),
              ],
            ),
          ],
        );

      case LogoVariant.stacked:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            buildMark(),
            const SizedBox(height: 16),
            Text(
              title,
              style: AppTypography.pageTitle.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 22,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: AppTypography.secondary.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        );
    }
  }
}
