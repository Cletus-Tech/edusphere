import 'package:supabase_flutter/supabase_flutter.dart';

/// Authenticated client for the Gigatic CBT proctoring Edge Function.
/// Live video tokens are short-lived; the server decides candidate/admin
/// permissions and never exposes LiveKit API secrets to the Flutter app.
class GigaticProctoringService {
  final SupabaseClient _client;

  GigaticProctoringService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<Map<String, dynamic>> issueLiveKitToken(String sessionId) async {
    final response = await _invoke({
      'action': 'issue_livekit_token',
      'session_id': sessionId,
    });
    return response;
  }

  Future<String> reportFaceAbsence({
    required String sessionId,
    Map<String, dynamic> evidence = const {},
  }) async {
    final response = await _invoke({
      'action': 'report_face_absence',
      'session_id': sessionId,
      'evidence': evidence,
    });
    final incidentId = response['incident_id'] as String?;
    if (incidentId == null || incidentId.isEmpty) {
      throw const FormatException('The malpractice incident was not recorded.');
    }
    return incidentId;
  }

  Future<void> submitExplanation({
    required String sessionId,
    required String incidentId,
    required String explanation,
  }) async {
    await _invoke({
      'action': 'submit_explanation',
      'session_id': sessionId,
      'incident_id': incidentId,
      'explanation': explanation,
    });
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    final response = await _client.functions.invoke(
      'gigatic-cbt-proctoring',
      body: body,
    );
    final data = response.data;
    if (response.status < 200 || response.status >= 300) {
      final message = data is Map ? data['error']?.toString() : null;
      throw Exception(message ?? 'The proctoring service could not complete the request.');
    }
    if (data is! Map) {
      throw const FormatException('The proctoring service returned an invalid response.');
    }
    return Map<String, dynamic>.from(data);
  }
}
