import 'package:flutter/material.dart';

import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';
import '../../theme/app_colors.dart';

/// Shared live brand mark used by authentication and other entry screens.
/// Reads the same admin-managed logo URL as the main Lenora splash.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 64, this.width = 220});

  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BrandingSettingsModel>(
      stream: BrandingService.instance.watch(),
      initialData: BrandingService.instance.current,
      builder: (context, snapshot) {
        final url = snapshot.data?.logoUrl?.trim();
        if (url != null && url.isNotEmpty) {
          return SizedBox(
            width: width,
            height: height,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _fallback(context),
            ),
          );
        }
        return _fallback(context);
      },
    );
  }

  Widget _fallback(BuildContext context) {
    return SizedBox(
      height: height,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Lenora',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: AppColors.primaryGreen,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
              ),
        ),
      ),
    );
  }
}
