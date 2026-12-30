import 'package:flutter/material.dart';

import '../../core/utils/result.dart';
import '../../repositories/user_repository.dart';
import '../../services/firebase/auth_service.dart';
import '../../services/firebase/messaging_service.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/state_views.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _passwordFormKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _userRepository = UserRepository();
  bool _loading = true;
  bool _savingPassword = false;
  bool _pushNotifications = true;
  bool _emailNotifications = true;
  String? _uid;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _loadError = 'Sign in to manage account settings.';
      });
      return;
    }
    _uid = uid;
    final result = await _userRepository.getById(uid);
    if (!mounted) return;
    switch (result) {
      case Success(data: final profile):
        if (profile == null) {
          setState(() {
            _loading = false;
            _loadError = 'Your account profile could not be loaded.';
          });
          return;
        }
        final storedPush = profile.notificationSettings['push'] as bool? ?? false;
        final deviceAllowsPush = storedPush &&
            await MessagingService.instance.hasPushPermission();
        if (!mounted) return;
        setState(() {
          _pushNotifications = deviceAllowsPush;
          _emailNotifications =
              profile.notificationSettings['email'] as bool? ?? true;
          _loading = false;
        });
      case Failure(message: final message):
        setState(() {
          _loading = false;
          _loadError = message;
        });
    }
  }

  Future<void> _saveNotificationSettings() async {
    final uid = _uid;
    if (uid == null) return;
    final result = await _userRepository.updateNotificationSettings(
      uid: uid,
      notificationSettings: {
        'push': _pushNotifications,
        'email': _emailNotifications,
      },
    );
    if (!mounted) return;
    switch (result) {
      case Success():
        AppSnackbar.success(context, 'Notification preferences saved.');
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  Future<void> _resetPreferences() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore default preferences?'),
        content: const Text('Your notification and personal app preferences will return to Lenora defaults. Your profile, learning records and password will not change.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Restore defaults')),
        ],
      ),
    );
    if (confirmed != true || _uid == null) return;
    final result = await _userRepository.resetUserPreferences(_uid!);
    if (!mounted) return;
    switch (result) {
      case Success():
        setState(() { _pushNotifications = false; _emailNotifications = true; });
        AppSnackbar.success(context, 'Your preferences have been restored.');
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  Future<void> _changePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;
    setState(() => _savingPassword = true);
    final result = await AuthService().changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
    );
    if (!mounted) return;
    setState(() => _savingPassword = false);
    switch (result) {
      case Success():
        _currentPasswordController.clear();
        _newPasswordController.clear();
        AppSnackbar.success(context, 'Password changed.');
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account & Security')),
      body: _loading
          ? const LoadingView()
          : _loadError != null
              ? ErrorView(message: _loadError!, onRetry: _load)
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        const Text(
                          'Notification preferences',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _pushNotifications,
                          title: const Text('Push notifications'),
                          onChanged: (value) async {
                            if (value) {
                              final enabled = await MessagingService.instance
                                  .enablePushNotifications();
                              if (!context.mounted) return;
                              if (!enabled) {
                                setState(() => _pushNotifications = false);
                                AppSnackbar.error(
                                  context,
                                  'Allow notifications on this device to enable push alerts.',
                                );
                                return;
                              }
                            }
                            if (!context.mounted) return;
                            setState(() => _pushNotifications = value);
                            await _saveNotificationSettings();
                            if (!value) {
                              await MessagingService.instance.disablePushNotifications();
                            }
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _emailNotifications,
                          title: const Text('Email notifications'),
                          onChanged: (value) async {
                            setState(() => _emailNotifications = value);
                            await _saveNotificationSettings();
                          },
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _resetPreferences,
                            icon: const Icon(Icons.restart_alt_rounded),
                            label: const Text('Restore default preferences'),
                          ),
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Change password',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Form(
                          key: _passwordFormKey,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _currentPasswordController,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Current password',
                                ),
                                validator: (value) =>
                                    value == null || value.isEmpty
                                        ? 'Enter your current password.'
                                        : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _newPasswordController,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'New password',
                                ),
                                validator: (value) =>
                                    value == null || value.length < 8
                                        ? 'Use at least 8 characters.'
                                        : null,
                              ),
                              const SizedBox(height: 20),
                              PrimaryButton(
                                label: 'Change password',
                                isLoading: _savingPassword,
                                onPressed:
                                    _savingPassword ? null : _changePassword,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
