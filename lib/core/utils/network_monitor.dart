import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import 'app_logger.dart';

/// App-wide network-interface awareness.
///
/// Connectivity events only indicate whether a Wi-Fi/mobile interface is
/// available. They do not prove that the internet or Lenora's backend can be
/// reached. Individual requests must still handle timeouts and server errors.
class NetworkMonitor {
  NetworkMonitor._();

  static final NetworkMonitor instance = NetworkMonitor._();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  bool _isOnline = true;

  /// Whether an active network interface is currently reported.
  bool get isOnline => _isOnline;

  /// Emits only when the reported network-interface state changes.
  Stream<bool> get onStatusChange => _controller.stream;

  Future<void> start() async {
    if (_subscription != null) return;

    try {
      final initial = await _connectivity.checkConnectivity();
      _setOnline(_hasConnection(initial), emit: false);
    } catch (error, stackTrace) {
      // Unknown connectivity must not block application startup. Keep the
      // last-known state and allow the event subscription to recover it.
      AppLogger.warning(
        'Initial connectivity check failed; continuing startup.',
        tag: 'network',
        error: error,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'network');
    }

    try {
      _subscription = _connectivity.onConnectivityChanged.listen(
        (results) => _setOnline(_hasConnection(results)),
        onError: (Object error, StackTrace stackTrace) {
          AppLogger.warning(
            'Connectivity event stream failed.',
            tag: 'network',
            error: error,
          );
          AppLogger.debug(stackTrace.toString(), tag: 'network');
        },
        cancelOnError: false,
      );
    } catch (error, stackTrace) {
      AppLogger.warning(
        'Connectivity monitoring could not be started.',
        tag: 'network',
        error: error,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'network');
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  /// Refreshes the last-known interface state without allowing a plugin
  /// exception to escape into a screen or startup flow.
  Future<bool> checkNow() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _setOnline(_hasConnection(result));
    } catch (error, stackTrace) {
      AppLogger.warning(
        'Connectivity refresh failed; retaining the last-known state.',
        tag: 'network',
        error: error,
      );
      AppLogger.debug(stackTrace.toString(), tag: 'network');
    }
    return _isOnline;
  }

  void _setOnline(bool online, {bool emit = true}) {
    if (_isOnline == online) return;
    _isOnline = online;
    AppLogger.info(
      online ? 'Network interface available' : 'No network interface',
      tag: 'network',
    );
    if (emit && !_controller.isClosed) {
      _controller.add(online);
    }
  }

  bool _hasConnection(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
