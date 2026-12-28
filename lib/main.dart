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

  // Firebase is temporarily retained only for legacy modules that have
  // not yet been migrated. Authentication is now handled by Supabase.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    if (kDebugMode) debugPrint('Legacy Firebase initialization skipped: $e');
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const LenoraApp(),
    ),
  );

  // Legacy Firestore-backed services remain isolated during the staged
  // migration. They will be re-enabled after their repositories move to
  // Supabase; the app's startup and authentication no longer depend on them.
  if (Firebase.apps.isNotEmpty) {
    unawaited(() async {
      try {
        await MessagingService().initialize();
        FeatureFlagService.instance.start();
        BrandingService.instance.start();
        DashboardConfigService.instance.start();
        UploadEngine.instance.start();
      } catch (e) {
        if (kDebugMode) debugPrint('Legacy background service init failed: $e');
      }
    }());
  }
}
