import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'services/config/branding_service.dart';
import 'services/config/dashboard_config_service.dart';
import 'services/config/feature_flag_service.dart';
import 'services/firebase/firebase_options.dart';
import 'services/firebase/auth_service.dart';
import 'services/firebase/messaging_service.dart';
import 'services/upload/upload_engine.dart';
import 'services/supabase/supabase_config.dart';
import 'theme/theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  AuthService().startPathwaySync();

  // Load the last-known branding before runApp so the configured logo is
  // visible immediately instead of briefly showing the built-in fallback.
  try {
    await BrandingService.instance.initialize();
  } catch (e) {
    if (kDebugMode) debugPrint('Cached branding unavailable: $e');
    BrandingService.instance.start();
  }

  // Firebase is retained only as the current push-notification transport.
  // Authentication, database reads/writes, and file storage are Supabase-only.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    if (kDebugMode) debugPrint('Push notification transport unavailable: $e');
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const LenoraApp(),
    ),
  );

  // Start Supabase-backed remote configuration and upload services regardless
  // of whether Firebase push notifications are configured on this platform.
  unawaited(() async {
    try {
      FeatureFlagService.instance.start();
      DashboardConfigService.instance.start();
      UploadEngine.instance.start();
    } catch (e) {
      if (kDebugMode) debugPrint('Supabase background service init failed: $e');
    }

    if (Firebase.apps.isNotEmpty) {
      try {
        await MessagingService.instance.initialize();
      } catch (e) {
        if (kDebugMode) debugPrint('Push notification initialization failed: $e');
      }
    }
  }());
}
