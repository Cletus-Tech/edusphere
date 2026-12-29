import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/utils/network_monitor.dart';
import 'core/routes/app_routes.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class LenoraApp extends StatelessWidget {
  const LenoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      title: 'Lenora',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeProvider.flutterThemeMode,
      initialRoute: AppRoutes.splash,
      routes: AppRoutes.routes,
      builder: (context, child) => _NetworkStatusShell(
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

/// A small, non-blocking status strip. It only reports the absence of a
/// network interface; it does not claim that an available interface guarantees
/// internet or backend access.
class _NetworkStatusShell extends StatelessWidget {
  const _NetworkStatusShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: NetworkMonitor.instance.onStatusChange,
      initialData: NetworkMonitor.instance.isOnline,
      builder: (context, snapshot) {
        final hasNetworkInterface = snapshot.data ?? true;
        return Column(
          children: [
            if (!hasNetworkInterface)
              Material(
                color: const Color(0xFF674500),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.wifi_off_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'No network connection detected. Some features may be unavailable.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}
