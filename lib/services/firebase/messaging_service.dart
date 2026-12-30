import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app.dart';
import '../../core/routes/app_routes.dart';
import '../../features/home/notifications_screen.dart';

/// Firebase Cloud Messaging is only the delivery transport. Notification
/// history, read state and user identity remain in Supabase.
class MessagingService {
  MessagingService._();
  static final MessagingService instance = MessagingService._();

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<String>? _tokenSubscription;
  String? _registeredUid;
  String? _lastAuthUid;
  String? _lastToken;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (error) {
      if (kDebugMode) debugPrint('Foreground notification presentation setup failed: $error');
    }

    FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title ?? 'Lenora update';
      final body = message.notification?.body ?? '';
      rootScaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(body.isEmpty ? title : '$title: $body'),
          action: SnackBarAction(
            label: 'VIEW',
            onPressed: () => _openMessageTarget(message),
          ),
        ),
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_openMessageTarget);

    _tokenSubscription = _messaging.onTokenRefresh.listen((_) async {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        try {
          await _registerIfAlreadyAllowed(uid);
        } catch (error) {
          if (kDebugMode) debugPrint('Could not refresh Lenora push registration: $error');
        }
      }
    });

    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((state) async {
      try {
        final nextUid = state.session?.user.id;
        if (nextUid == null) {
          await _removeCurrentRegistration(fallbackUid: _lastAuthUid);
          _lastAuthUid = null;
          return;
        }
        if (_registeredUid != null && _registeredUid != nextUid) {
          await _removeCurrentRegistration(fallbackUid: _lastAuthUid);
        }
        _lastAuthUid = nextUid;
        await _registerIfAlreadyAllowed(nextUid);
      } catch (error) {
        if (kDebugMode) debugPrint('Lenora push registration could not be synchronized: $error');
      }
    });

    try {
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _openMessageTarget(initialMessage));
      }
    } catch (error) {
      if (kDebugMode) debugPrint('Could not inspect the initial push message: $error');
    }
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid != null) {
      _lastAuthUid = uid;
      await _registerIfAlreadyAllowed(uid);
    }
  }

  Future<bool> hasPushPermission() async {
    try {
      final settings = await _messaging.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  /// Requests permission only when the user explicitly enables push in settings.
  Future<bool> enablePushNotifications() async {
    try {
      if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        return false;
      }
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final allowed = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) return false;
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return false;
      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) return false;
      await _saveToken(uid, token);
      return true;
    } catch (error) {
      if (kDebugMode) debugPrint('Could not enable Lenora push notifications: $error');
      return false;
    }
  }

  Future<void> disablePushNotifications() => _removeCurrentRegistration(
        fallbackUid: Supabase.instance.client.auth.currentUser?.id,
      );

  Future<void> _registerIfAlreadyAllowed(String uid) async {
    if (kIsWeb) return;
    final profile = await Supabase.instance.client
        .from('profiles')
        .select('notification_settings')
        .eq('id', uid)
        .maybeSingle();
    final preferences = profile?['notification_settings'] as Map<String, dynamic>? ?? {};
    if (preferences['push'] != true) {
      await _removeCurrentRegistration(fallbackUid: uid);
      return;
    }
    final settings = await _messaging.getNotificationSettings();
    final allowed = settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
    if (!allowed) return;
    final token = await _messaging.getToken();
    if (token != null && token.isNotEmpty) await _saveToken(uid, token);
  }

  Future<void> _saveToken(String uid, String token) async {
    if (kIsWeb) return;
    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
    if (platform == null) return;
    final previousToken = _lastToken;
    final previousUid = _registeredUid;
    if (previousToken != null && previousToken != token && previousUid == uid) {
      await Supabase.instance.client.rpc(
        'lenora_unregister_device_token',
        params: {'p_token': previousToken},
      );
    }
    // The authenticated RPC derives user_id from auth.uid() and safely
    // transfers a refreshed FCM token if it was left under a prior account.
    await Supabase.instance.client.rpc(
      'lenora_register_device_token',
      params: {'p_token': token, 'p_platform': platform},
    );
    _registeredUid = uid;
    _lastAuthUid = uid;
    _lastToken = token;
  }

  Future<void> _removeCurrentRegistration({String? fallbackUid}) async {
    final uid = _registeredUid ?? fallbackUid;
    String? token = _lastToken;
    if (token == null) {
      try {
        token = await _messaging.getToken();
      } catch (_) {
        // Firebase may be unavailable on this platform or during sign-out.
      }
    }
    if (uid != null && token != null &&
        Supabase.instance.client.auth.currentUser?.id == uid) {
      try {
        await Supabase.instance.client.rpc(
          'lenora_unregister_device_token',
          params: {'p_token': token},
        );
      } catch (error) {
        if (kDebugMode) debugPrint('Could not unregister Lenora push token: $error');
      }
    }
    _registeredUid = null;
    _lastToken = null;
    _lastAuthUid = null;
  }

  void _openMessageTarget(RemoteMessage message) {
    final notificationId = message.data['notification_id']?.toString();
    if (notificationId != null && notificationId.isNotEmpty) {
      unawaited(_markNotificationRead(notificationId));
    }
    final destination = message.data['href']?.toString();
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return;
    if (destination != null && AppRoutes.routes.containsKey(destination)) {
      navigator.pushNamed(destination);
      return;
    }
    _openNotifications();
  }

  Future<void> _markNotificationRead(String notificationId) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await Supabase.instance.client
          .from('lenora_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', notificationId)
          .eq('user_id', uid);
    } catch (error) {
      if (kDebugMode) debugPrint('Could not mark opened push notification as read: $error');
    }
  }

  void _openNotifications() {
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return;
    navigator.push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    _initialized = false;
  }
}
