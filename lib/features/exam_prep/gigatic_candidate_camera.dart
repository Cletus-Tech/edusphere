import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/app_settings_models.dart';
import '../../repositories/settings_repository.dart';

/// Publishes the candidate's camera to the private LiveKit room for this exam.
/// Camera starts only after the candidate explicitly agrees.
class GigaticCandidateCamera extends StatefulWidget {
  final String sessionId;
  const GigaticCandidateCamera({super.key, required this.sessionId});

  @override
  State<GigaticCandidateCamera> createState() => _GigaticCandidateCameraState();
}

class _GigaticCandidateCameraState extends State<GigaticCandidateCamera> {
  Room? _room;
  VideoTrack? _track;
  bool _starting = false;
  String? _error;

  Future<void> _start() async {
    if (_starting || _room != null) return;
    setState(() { _starting = true; _error = null; });
    try {
      final agree = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Camera monitoring required'),
          content: const Text(
            'This exam uses Gigatic CBT camera monitoring. Your camera will remain active during the exam and authorised exam administrators may view the live feed. The feed is used for supervision and is not recorded by Lenora.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel exam')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Agree and continue')),
          ],
        ),
      );
      if (agree != true) {
        if (mounted) setState(() { _starting = false; _error = 'Camera permission is required for this supervised exam.'; });
        return;
      }
      final response = await Supabase.instance.client.functions.invoke(
        'gigatic-cbt-proctoring',
        body: {'action': 'issue_livekit_token', 'session_id': widget.sessionId},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final room = Room();
      await room.connect(data['url'] as String, data['token'] as String);
      final localParticipant = room.localParticipant;
      if (localParticipant == null) {
        throw StateError('The camera participant could not be initialized.');
      }
      await localParticipant.setCameraEnabled(true);
      final publications = localParticipant.videoTrackPublications.values;
      final publication = publications.isEmpty ? null : publications.first;
      if (publication?.track is VideoTrack) _track = publication!.track as VideoTrack;
      if (!mounted) {
        await room.disconnect();
        return;
      }
      setState(() { _room = room; _starting = false; });
    } catch (error) {
      if (mounted) setState(() {
        _starting = false;
        _error = 'Camera could not start: ${error.toString()}';
      });
    }
  }

  @override
  void dispose() {
    final room = _room;
    if (room != null) {
      room.localParticipant?.setCameraEnabled(false);
      room.disconnect();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CbtSettingsModel>(
      stream: AppSettingsRepository().watchCbtSettings(),
      builder: (context, snapshot) {
        if (!(snapshot.data?.gigaticCbtEnabled ?? false)) return const SizedBox.shrink();
        return _buildCameraPanel(context);
      },
    );
  }

  Widget _buildCameraPanel(BuildContext context) {
    if (_room == null) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.videocam_outlined), SizedBox(width: 8), Text('Gigatic camera supervision')]),
            const SizedBox(height: 8),
            const Text('Your camera must remain on and your face visible throughout this supervised exam.'),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: _starting ? null : _start,
              child: _starting ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Enable camera and continue'),
            )),
          ]),
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.videocam, color: Colors.green), SizedBox(width: 8), Text('Camera active · supervised exam')]),
          const SizedBox(height: 8),
          if (_track != null)
            SizedBox(height: 150, width: double.infinity, child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: VideoTrackRenderer(_track!),
            ))
          else
            const SizedBox(height: 70, child: Center(child: Text('Camera connected; preview is initializing.'))),
        ]),
      ),
    );
  }
}
