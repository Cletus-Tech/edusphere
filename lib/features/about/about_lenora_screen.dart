import 'package:flutter/material.dart';

import '../../shared/widgets/custom_card.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class AboutLenoraScreen extends StatelessWidget {
  const AboutLenoraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;

    return Scaffold(
      appBar: AppBar(title: const Text('About Lenora')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CustomCard(
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 34,
                  backgroundColor: AppColors.primaryGreen,
                  child: Icon(Icons.school_outlined, color: AppColors.highlightGold, size: 34),
                ),
                const SizedBox(height: 16),
                Text('LENORA', style: AppTextStyles.headlineLarge(textColor)),
                const SizedBox(height: 4),
                Text('Learn. Grow. Achieve.', style: AppTextStyles.bodyLarge(AppColors.primaryGreen)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Learning, built around you', style: AppTextStyles.titleMedium(textColor)),
          const SizedBox(height: 8),
          Text(
            'Lenora brings academic discovery, learning resources and examination preparation '
            'together to support students through their education journey.',
            style: AppTextStyles.bodyMedium(bodyColor),
          ),
          const SizedBox(height: 16),
          Text('A Cletus Tech product', style: AppTextStyles.titleMedium(textColor)),
        ],
      ),
    );
  }
}
