import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'app_chip.dart';

/// Consistent premium indicator used across Lenora content cards.
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppChip(
      label: 'Premium',
      accent: AppColors.highlightOrange,
      selected: true,
    );
  }
}
