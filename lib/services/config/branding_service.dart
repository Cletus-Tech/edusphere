import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/app_settings_models.dart';
import '../../core/utils/app_logger.dart';
import '../../repositories/settings_repository.dart';
import '../audit/audit_log_service.dart';

/// Reads `settings/branding` so logo, splash image, colors, app title,
/// tagline, and announcement banners can change without an app store
/// release. `app_theme.dart`/`app_colors.dart` still define the design
/// *system* (spacing, typography, the dark-luxury gold palette default);
/// this service supplies the *content* layered on top of it.
class BrandingService {
  BrandingService._();
  static final BrandingService instance = BrandingService._();

  final AppSettingsRepository _repository = AppSettingsRepository();

  BrandingSettingsModel _current = const BrandingSettingsModel();
  StreamSubscription<BrandingSettingsModel>? _subscription;
  final _controller = StreamController<BrandingSettingsModel>.broadcast();
  static const String _cacheKey = 'lenora_cached_branding_v1';

  /// Hydrate the last known branding before the first frame, then subscribe
  /// to Supabase for updates. This prevents the default logo flashing before
  /// the administrator's configured logo arrives from the network.
  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final cached = preferences.getString(_cacheKey);
    if (cached != null && cached.isNotEmpty) {
      try {
        _current = BrandingSettingsModel.fromMap(
          Map<String, dynamic>.from(jsonDecode(cached) as Map),
        );
      } catch (_) {
        await preferences.remove(_cacheKey);
      }
    }
    start();
  }

  BrandingSettingsModel get current => _current;

  void start() {
    _subscription ??= _repository.watchBranding().listen(
      (branding) {
        _current = branding;
        _controller.add(branding);
        unawaited(_cacheBranding(branding));
      },
      onError: (Object error, StackTrace stackTrace) {
        AppLogger.warning(
          'Live branding updates are temporarily unavailable; keeping the last known logo and colors.',
          tag: 'branding',
          error: error,
        );
        AppLogger.debug(stackTrace.toString(), tag: 'branding');
      },
    );
  }

  Future<void> _cacheBranding(BrandingSettingsModel branding) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_cacheKey, jsonEncode(branding.toMap()));
    } catch (_) {
      // The live Supabase stream remains authoritative if local caching fails.
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }

  /// Replay the latest branding settings to late subscribers. Without this,
  /// the logo/header can miss the initial Supabase snapshot when its service
  /// starts just before the first widget subscribes to this broadcast stream.
  Stream<BrandingSettingsModel> watch() => Stream<BrandingSettingsModel>.multi((controller) {
        controller.add(_current);
        final subscription = _controller.stream.listen(
          controller.add,
          onError: controller.addError,
          onDone: controller.close,
        );
        controller.onCancel = () { subscription.cancel(); };
      });

  /// Stage 3.6.2 Part 3 — every branding update (logo, splash image,
  /// theme, contact info, social links, website, WhatsApp/email/phone)
  /// now logs a before/after audit entry. `_current` is whatever this
  /// service last streamed from Firestore, so the "before" side reflects
  /// the live value even if the admin screen was opened a while ago.
  Future<void> update(BrandingSettingsModel branding) async {
    final previous = _current;
    await _repository.saveBranding(branding);
    // Publish the saved values locally as well as relying on the remote
    // stream echo. Authentication screens and headers update immediately.
    _current = branding;
    _controller.add(branding);
    unawaited(_cacheBranding(branding));
    AuditLogService.instance.logBrandingChange(
      previousValues: previous.toMap(),
      newValues: branding.toMap(),
    );
  }
}
