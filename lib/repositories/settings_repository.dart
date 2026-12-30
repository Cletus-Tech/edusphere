import 'dart:async';

import 'package:uuid/uuid.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import '../models/app_settings_models.dart';
import '../services/audit/audit_log_service.dart';

/// Supabase-backed remote configuration repositories for Lenora.
class FeatureFlagRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Stream<List<FeatureFlagModel>> watchAll() => _client
      .from('lenora_feature_flags')
      .stream(primaryKey: ['feature_key'])
      .order('label')
      .map((rows) => rows.map((row) => FeatureFlagModel.fromMap({
            'label': row['label'],
            'isEnabled': row['is_enabled'],
            'enabledForInstitutionIds': row['enabled_for_institution_ids'],
            'minAppVersion': row['min_app_version'],
            'description': row['description'],
          }, row['feature_key'] as String)).toList());

  Stream<FeatureFlagModel?> watchFlag(String featureKey) => _client
      .from('lenora_feature_flags')
      .stream(primaryKey: ['feature_key'])
      .eq('feature_key', featureKey)
      .map((rows) => rows.isEmpty
          ? null
          : FeatureFlagModel.fromMap({
              'label': rows.first['label'],
              'isEnabled': rows.first['is_enabled'],
              'enabledForInstitutionIds': rows.first['enabled_for_institution_ids'],
              'minAppVersion': rows.first['min_app_version'],
              'description': rows.first['description'],
            }, featureKey));

  Future<void> save(FeatureFlagModel model) async {
    await _client.from('lenora_feature_flags').upsert({
      'feature_key': model.featureKey,
      'label': model.label,
      'is_enabled': model.isEnabled,
      'enabled_for_institution_ids': model.enabledForInstitutionIds.toList(),
      'min_app_version': model.minAppVersion,
      'description': model.description,
      'updated_at': DateTime.now().toIso8601String(),
      'updated_by': _client.auth.currentUser?.id,
    });
  }
}

class BannerRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String newId() => const Uuid().v4();

  Stream<List<BannerModel>> watchActive() => _watch().map(
        (rows) => rows
            // Keep scheduled rows in memory so DashboardConfigService can
            // activate them when their start time arrives without requiring
            // an admin to edit the row again.
            .where((row) => row['is_active'] == true)
            .map(_fromRow)
            .toList()
          ..sort((a, b) => a.order.compareTo(b.order)),
      );

  Stream<List<BannerModel>> watchAllForAdmin() => _watch()
      .map((rows) => rows.map(_fromRow).toList()..sort((a, b) => a.order.compareTo(b.order)));

  Stream<List<Map<String, dynamic>>> _watch() =>
      _client.from('lenora_banners').stream(primaryKey: ['banner_id']).order('display_order');

  BannerModel _fromRow(Map<String, dynamic> row) => BannerModel.fromMap({
        'imageUrl': row['image_url'],
        'mediaUrl': row['media_url'],
        'mediaType': row['media_type'],
        'title': row['title'],
        'subtitle': row['subtitle'],
        'textAnimation': row['text_animation'],
        'transitionStyle': row['transition_style'],
        'colorPreset': row['color_preset'],
        'textColor': row['text_color'],
        'overlayOpacity': row['overlay_opacity'],
        'durationSeconds': row['duration_seconds'],
        'deepLink': row['deep_link'],
        'externalUrl': row['external_url'],
        'ctaLabel': row['cta_label'],
        'secondaryCtaLabel': row['secondary_cta_label'],
        'secondaryExternalUrl': row['secondary_external_url'],
        'secondaryDeepLink': row['secondary_deep_link'],
        'order': row['display_order'],
        'isActive': row['is_active'],
        'startsAt': row['starts_at'] == null ? null : DateTime.tryParse(row['starts_at'] as String),
        'endsAt': row['ends_at'] == null ? null : DateTime.tryParse(row['ends_at'] as String),
      }, row['banner_id'] as String);

  Future<void> saveBanner(BannerModel banner, {BannerModel? previous}) async {
    await _client.from('lenora_banners').upsert({
      'banner_id': banner.bannerId,
      'image_url': banner.imageUrl,
      'media_url': banner.mediaUrl,
      'media_type': banner.mediaType,
      'title': banner.title,
      'subtitle': banner.subtitle,
      'text_animation': banner.textAnimation,
      'transition_style': banner.transitionStyle,
      'color_preset': banner.colorPreset,
      'text_color': banner.textColor,
      'overlay_opacity': banner.overlayOpacity,
      'duration_seconds': banner.durationSeconds,
      'deep_link': banner.deepLink,
      'external_url': banner.externalUrl,
      'cta_label': banner.ctaLabel,
      'secondary_cta_label': banner.secondaryCtaLabel,
      'secondary_external_url': banner.secondaryExternalUrl,
      'secondary_deep_link': banner.secondaryDeepLink,
      'display_order': banner.order,
      'is_active': banner.isActive,
      'starts_at': banner.startsAt?.toIso8601String(),
      'ends_at': banner.endsAt?.toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
      'updated_by': _client.auth.currentUser?.id,
    });
    AuditLogService.instance.logSettingsChange(
      targetId: banner.bannerId,
      targetTitle: banner.title ?? banner.bannerId,
      previousValues: previous?.toMap(),
      newValues: banner.toMap(),
    );
  }

  Future<void> removeBanner(BannerModel banner) async {
    await _client.from('lenora_banners').delete().eq('banner_id', banner.bannerId);
    AuditLogService.instance.logSettingsChange(
      targetId: banner.bannerId,
      targetTitle: banner.title ?? banner.bannerId,
      previousValues: banner.toMap(),
      newValues: null,
    );
  }
}

/// Stores each singleton configuration object as one JSON value keyed by
/// its stable document name. Feature flags and banners use normalized tables.
class AppSettingsRepository {
  final SupabaseClient _client = Supabase.instance.client;
  final FeatureFlagRepository featureFlags = FeatureFlagRepository();
  final BannerRepository banners = BannerRepository();

  Stream<Map<String, dynamic>?> _watchSetting(String key) => _client
      .from('lenora_app_settings')
      .stream(primaryKey: ['key'])
      .eq('key', key)
      .map((rows) => rows.isEmpty ? null : Map<String, dynamic>.from(rows.first['value'] as Map));

  Future<void> _saveSetting(String key, Map<String, dynamic> value) async {
    await _client.from('lenora_app_settings').upsert({
      'key': key,
      'value': value,
      'updated_at': DateTime.now().toIso8601String(),
      'updated_by': _client.auth.currentUser?.id,
    });
  }

  /// Restores only the explicitly selected admin configuration sections.
  /// No section is reset unless its corresponding option is true.
  /// Promotional banners, users, learning content and exam records are untouched.
  Future<void> restoreAdminDefaults({
    bool branding = false,
    bool dashboard = false,
    bool appConfig = false,
    bool uploads = false,
    bool cbt = false,
    bool featureFlags = false,
  }) async {
    if (branding) await saveBranding(const BrandingSettingsModel());
    if (dashboard) {
      // Reset visibility/pinning only. Preserve all configured dashboard cards
      // so a reset cannot make shipped modules disappear from the home screen.
      final currentDashboard = await watchDashboard().first;
      await saveDashboard(DashboardConfigModel(cards: currentDashboard.cards));
    }
    if (appConfig) await saveAppConfig(const AppConfigModel());
    if (uploads) await saveUploadSettings(const UploadSettingsModel());
    if (cbt) await saveCbtSettings(const CbtSettingsModel());

    if (featureFlags) {
      final existingFlags = await _client.from('lenora_feature_flags').select('feature_key,label');
      for (final row in existingFlags) {
        await _client.from('lenora_feature_flags').upsert({
          'feature_key': row['feature_key'],
          'label': row['label'],
          'is_enabled': true,
          'enabled_for_institution_ids': <String>[],
          'min_app_version': null,
          'description': null,
          'updated_at': DateTime.now().toIso8601String(),
          'updated_by': _client.auth.currentUser?.id,
        });
      }
    }
  }

  Stream<BrandingSettingsModel> watchBranding() => _watchSetting(AppConstants.brandingSettingsDoc)
      .map((value) => value == null ? const BrandingSettingsModel() : BrandingSettingsModel.fromMap(value));

  Future<void> saveBranding(BrandingSettingsModel model) =>
      _saveSetting(AppConstants.brandingSettingsDoc, model.toMap());

  Stream<DashboardConfigModel> watchDashboard() => _watchSetting(AppConstants.dashboardSettingsDoc)
      .map((value) => value == null ? const DashboardConfigModel() : DashboardConfigModel.fromMap(value));

  Future<void> saveDashboard(DashboardConfigModel model) =>
      _saveSetting(AppConstants.dashboardSettingsDoc, model.toMap());

  Stream<AppConfigModel> watchAppConfig() => _watchSetting(AppConstants.appSettingsDoc)
      .map((value) => value == null ? const AppConfigModel() : AppConfigModel.fromMap(value));

  Future<void> saveAppConfig(AppConfigModel model, {AppConfigModel? previous}) async {
    await _saveSetting(AppConstants.appSettingsDoc, model.toMap());
    AuditLogService.instance.logSettingsChange(
      targetId: AppConstants.appSettingsDoc,
      targetTitle: 'App Settings',
      previousValues: previous?.toMap(),
      newValues: model.toMap(),
    );
  }

  Stream<UploadSettingsModel> watchUploadSettings() => _watchSetting(AppConstants.uploadSettingsDoc)
      .map((value) => value == null ? const UploadSettingsModel() : UploadSettingsModel.fromMap(value));

  Future<void> saveUploadSettings(UploadSettingsModel model, {UploadSettingsModel? previous}) async {
    await _saveSetting(AppConstants.uploadSettingsDoc, model.toMap());
    AuditLogService.instance.logSettingsChange(
      targetId: AppConstants.uploadSettingsDoc,
      targetTitle: 'Upload Settings',
      previousValues: previous?.toMap(),
      newValues: model.toMap(),
    );
  }

  Stream<CbtSettingsModel> watchCbtSettings() => _watchSetting(AppConstants.cbtSettingsDoc)
      .map((value) => value == null ? const CbtSettingsModel() : CbtSettingsModel.fromMap(value));

  Future<void> saveCbtSettings(CbtSettingsModel model, {CbtSettingsModel? previous}) async {
    await _saveSetting(AppConstants.cbtSettingsDoc, model.toMap());
    AuditLogService.instance.logSettingsChange(
      targetId: AppConstants.cbtSettingsDoc,
      targetTitle: 'CBT Settings',
      previousValues: previous?.toMap(),
      newValues: model.toMap(),
    );
  }
}
