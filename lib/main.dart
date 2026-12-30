import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/utils/app_logger.dart';
import 'theme/theme_provider.dart';
import 'services/config/app_startup_service.dart';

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

    // Render Lenora immediately. Android's native launch window remains
    // visible until this first frame; backend/plugin work runs afterwards.
    runApp(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: const LenoraApp(),
      ),
    );
    unawaited(AppStartupService.ready);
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
