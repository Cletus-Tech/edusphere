import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/app_logger.dart';
import '../../core/utils/network_monitor.dart';
import '../firebase/firebase_options.dart';
import '../firebase/auth_service.dart';
import '../firebase/messaging_service.dart';
import '../supabase/supabase_config.dart';
import 'branding_service.dart';
import 'dashboard_config_service.dart';
import 'feature_flag_service.dart';
import '../upload/upload_engine.dart';

/// Starts backend and device services after the first Flutter frame can be
/// rendered. The native Android launch screen stays visible while Flutter
/// starts, and the branded Flutter splash is not held behind initialization.
class AppStartupService {
  AppStartupService._();

  static Future<void>? _initialization;
  static bool supabaseReady = false;

  static Future<void> get ready => _initialization ??= _initialize();

  static Future<void> _initialize() async {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
      supabaseReady = true;
      AuthService().startPathwaySync();
    } catch (error, stackTrace) {
      AppLogger.error(
        'Supabase startup failed; showing Lenora so the user can retry.',
        tag: 'startup',
        error: error,
        stackTrace: stackTrace,
      );
    }

    await _runSafely('network monitor', () => NetworkMonitor.instance.start());
    await _runSafely('cached branding', () => BrandingService.instance.initialize());

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (error, stackTrace) {
      AppLogger.warning(
        'Push notification transport unavailable.',
        tag: 'startup',
        error: error,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'startup');
    }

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
        } catch (error, stackTrace) {
          AppLogger.warning(
            'Push notification initialization failed.',
            tag: 'startup',
            error: error,
          );
          AppLogger.debug(stackTrace.toString(), tag: 'startup');
        }
      }());
    }
  }

  static Future<void> _runSafely(
    String name,
    Future<void> Function() operation,
  ) async {
    try {
      await operation();
    } catch (error, stackTrace) {
      AppLogger.warning(
        '$name initialization failed; continuing startup.',
        tag: 'startup',
        error: error,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'startup');
    }
  }

  static void _startBackgroundService(String name, void Function() start) {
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
}
