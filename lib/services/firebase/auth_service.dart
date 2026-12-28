import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/result.dart';
import '../audit/audit_log_service.dart';

/// Small app-facing identity adapter so existing UI code can keep using
/// uid/displayName/photoURL while the backend moves from Firebase to Supabase.
class LenoraAuthUser {
  const LenoraAuthUser(this._user);
  final User _user;

  String get uid => _user.id;
  String? get email => _user.email;
  String? get displayName => _user.userMetadata?['full_name'] as String?;
  String? get photoURL => _user.userMetadata?['avatar_url'] as String?;
}

class AuthService {
  GoTrueClient get _auth => Supabase.instance.client.auth;

  LenoraAuthUser? get currentUser {
    final user = _auth.currentUser;
    return user == null ? null : LenoraAuthUser(user);
  }

  Stream<LenoraAuthUser?> get authStateChanges =>
      _auth.onAuthStateChange.map((state) =>
          state.session == null ? null : LenoraAuthUser(state.session!.user));

  Future<Result<LenoraAuthUser>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        AuditLogService.instance.logFailedLogin(email: email.trim());
        return const Result.failure('Login failed. Please try again.');
      }
      AuditLogService.instance.logLogin(uid: user.id);
      return Result.success(LenoraAuthUser(user));
    } catch (e) {
      AuditLogService.instance.logFailedLogin(email: email.trim());
      return Result.failure(friendlyErrorMessage(e));
    }
  }

  Future<Result<LenoraAuthUser>> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String educationStage,
    String? examTrack,
  }) async {
    try {
      final response = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'education_stage': educationStage,
          'exam_track': examTrack,
        },
      );
      final user = response.user;
      if (user == null) {
        return const Result.failure('Registration failed. Please try again.');
      }
      // The Supabase project's on_auth_user_created trigger creates
      // public.profiles from auth.users metadata; no client-side insert
      // or privileged key is required here.
      if (response.session == null) {
        return const Result.failure(
          'Your account was created. Check your email to confirm it, then sign in.',
        );
      }
      await Supabase.instance.client.from('profiles').update({
        'education_stage': educationStage,
        'exam_track': examTrack,
      }).eq('id', user.id);
      return Result.success(LenoraAuthUser(user));
    } catch (e) {
      return Result.failure(friendlyErrorMessage(e));
    }
  }

  Future<Result<void>> signInWithGoogle() async {
    try {
      final started = await _auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? Uri.base.origin : 'com.cletustech.lenora://login-callback',
      );
      return started
          ? const Result.success(null)
          : const Result.failure('Google sign-in could not be started.');
    } catch (e) {
      return Result.failure(friendlyErrorMessage(e));
    }
  }

  Future<Result<void>> sendPasswordResetEmail(String email) async {
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: kIsWeb ? Uri.base.origin : 'com.cletustech.lenora://reset-password',
      );
      final uid = currentUser?.uid;
      if (uid != null) {
        AuditLogService.instance.logPasswordResetRequested(
          uid: uid,
          email: email.trim(),
        );
      }
      return const Result.success(null);
    } catch (e) {
      return Result.failure(friendlyErrorMessage(e));
    }
  }

  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      return const Result.failure('You need to be signed in to change your password.');
    }
    try {
      await _auth.signInWithPassword(email: email, password: currentPassword);
      await _auth.updateUser(UserAttributes(password: newPassword));
      AuditLogService.instance.logPasswordChanged(uid: user.id);
      return const Result.success(null);
    } catch (e) {
      return Result.failure(friendlyErrorMessage(e));
    }
  }

  Future<void> signOut() async {
    final uid = currentUser?.uid;
    await _auth.signOut();
    if (uid != null) AuditLogService.instance.logLogout(uid: uid);
  }
}
