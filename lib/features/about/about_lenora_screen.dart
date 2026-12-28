import 'package:flutter/material.dart';

import '../../shared/widgets/custom_card.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';
import '../../shared/widgets/lenora_brand_header.dart';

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
                StreamBuilder<BrandingSettingsModel>(
                  stream: BrandingService.instance.watch(),
                  initialData: BrandingService.instance.current,
                  builder: (context, snapshot) {
                    final branding = snapshot.data ?? const BrandingSettingsModel();
                    final logo = branding.logoUrl;
                    return Column(
                      children: [
                        if (logo != null && logo.isNotEmpty)
                          Image.network(logo, height: 88, fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const LenoraBrandMark(height: 72))
                        else
                          const LenoraBrandMark(height: 72),
                        const SizedBox(height: 12),
                        Text(branding.appTitle.toUpperCase(),
                          style: AppTextStyles.headlineLarge(textColor)),
                        const SizedBox(height: 4),
                        Text(branding.tagline,
                          style: AppTextStyles.bodyLarge(AppColors.primaryGreen)),
                      ],
                    );
                  },
                ),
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
