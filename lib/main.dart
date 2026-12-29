import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/utils/app_logger.dart';
import 'core/utils/network_monitor.dart';
import 'services/config/branding_service.dart';
import 'services/config/dashboard_config_service.dart';
import 'services/config/feature_flag_service.dart';
import 'services/firebase/firebase_options.dart';
import 'services/firebase/auth_service.dart';
import 'services/firebase/messaging_service.dart';
import 'services/upload/upload_engine.dart';
import 'services/supabase/supabase_config.dart';
import 'theme/theme_provider.dart';

void main() {
  // Keep unexpected asynchronous failures inside one zone so a failed
  // background task is recorded instead of becoming an unhandled crash.
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    ErrorWidget.builder = (details) => const Material(
      color: Color(0xFFF7F7F5),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: Color(0xFF8A6A25),
                size: 34,
              ),
              SizedBox(height: 12),
              Text(
                "This part of Lenora couldn't load. Please go back and try again.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF303030),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      AppLogger.error(
        'Flutter framework error',
        tag: 'uncaught',
        error: details.exception,
        stackTrace: details.stack,
      );
    };

    PlatformDispatcher.instance.onError = (error, stackTrace) {
      AppLogger.error(
        'Uncaught platform error',
        tag: 'uncaught',
        error: error,
        stackTrace: stackTrace,
      );
      return true;
    };

    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
    AuthService().startPathwaySync();

    // Connectivity monitoring is advisory: a connected Wi-Fi/mobile
    // interface does not guarantee that the internet or backend is reachable.
    // Its startup must never prevent Lenora from opening.
    await NetworkMonitor.instance.start();

    // Load the last-known branding before runApp so the configured logo is
    // visible immediately instead of briefly showing the built-in fallback.
    try {
      await BrandingService.instance.initialize();
    } catch (e, stackTrace) {
      AppLogger.warning(
        'Cached branding unavailable; continuing with fallback branding.',
        tag: 'startup',
        error: e,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'startup');
      BrandingService.instance.start();
    }

    // Firebase is retained only as the current push-notification transport.
    // Authentication, database reads/writes, and file storage are Supabase-only.
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e, stackTrace) {
      AppLogger.warning(
        'Push notification transport unavailable.',
        tag: 'startup',
        error: e,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'startup');
    }

    runApp(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: const LenoraApp(),
      ),
    );

    // Start Supabase-backed remote configuration and upload services
    // independently. A failure in one service must not stop the others.
    _startBackgroundService('feature flags', FeatureFlagService.instance.start);
    _startBackgroundService(
      'dashboard configuration',
      DashboardConfigService.instance.start,
    );
    _startBackgroundService('upload engine', UploadEngine.instance.start);

    if (Firebase.apps.isNotEmpty) {
      unawaited(() async {
        try {
          await MessagingService.instance.initialize();
        } catch (e, stackTrace) {
          AppLogger.warning(
            'Push notification initialization failed.',
            tag: 'startup',
            error: e,
          );
          AppLogger.debug(stackTrace.toString(), tag: 'startup');
        }
      }());
    }
  }, (error, stackTrace) {
    AppLogger.error(
      'Uncaught application-zone error',
      tag: 'uncaught',
      error: error,
      stackTrace: stackTrace,
    );
  });
}

void _startBackgroundService(String name, void Function() start) {
  try {
    start();
  } catch (error, stackTrace) {
    AppLogger.error(
      'Could not start $name; the rest of Lenora will continue.',
      tag: 'startup',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
