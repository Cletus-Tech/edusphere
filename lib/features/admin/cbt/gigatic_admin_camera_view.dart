import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Administrator-only viewer for one candidate's private exam camera room.
class GigaticAdminCameraView extends StatefulWidget {
  final String sessionId;
  const GigaticAdminCameraView({super.key, required this.sessionId});

  @override
  State<GigaticAdminCameraView> createState() => _GigaticAdminCameraViewState();
}

class _GigaticAdminCameraViewState extends State<GigaticAdminCameraView> {
  static Future<void>? _initialization;
  Room? _room;
  VideoTrack? _track;
  Timer? _refresh;
  bool _loading = false;
  String? _error;

  Future<void> _connect() async {
    if (_loading || _room != null) return;
    setState(() { _loading = true; _error = null; });
    try {
      _initialization ??= LiveKitClient.initialize();
      await _initialization;
      final response = await Supabase.instance.client.functions.invoke(
        'gigatic-cbt-proctoring',
        body: {'action': 'issue_livekit_token', 'session_id': widget.sessionId},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final room = Room();
      await room.connect(data['url'] as String, data['token'] as String);
      if (!mounted) { await room.disconnect(); return; }
      setState(() { _room = room; _loading = false; });
      _refresh = Timer.periodic(const Duration(seconds: 1), (_) {
        final participants = room.remoteParticipants.values;
        VideoTrack? found;
        for (final participant in participants) {
          for (final publication in participant.videoTrackPublications.values) {
            if (publication.track is VideoTrack) {
              found = publication.track as VideoTrack;
              break;
            }
          }
          if (found != null) break;
        }
        if (mounted && found != _track) setState(() => _track = found);
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = error.toString(); });
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _room?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_room == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        OutlinedButton.icon(
          onPressed: _loading ? null : _connect,
          icon: const Icon(Icons.videocam),
          label: Text(_loading ? 'Connecting…' : 'Open candidate live camera'),
        ),
      ]);
    }
    if (_track == null) {
      return const SizedBox(height: 110, child: Center(child: Text('Waiting for candidate camera…')));
    }
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: VideoTrackRenderer(_track!)),
    );
  }
}
