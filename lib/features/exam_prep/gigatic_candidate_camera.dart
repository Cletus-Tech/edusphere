import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/exam_prep/malpractice_incident_screen.dart';
import '../../models/app_settings_models.dart';
import '../../repositories/settings_repository.dart';
import '../../services/cbt/gigatic_face_detector.dart';
import '../../services/cbt/gigatic_proctoring_service.dart';

/// Publishes the candidate's camera to a private LiveKit exam room and checks
/// the rendered camera stream for face visibility. The ML Kit check analyses
/// snapshots of the same preview that is published; it does not open a second
/// camera session.
class GigaticCandidateCamera extends StatefulWidget {
  final String sessionId;
  final ValueChanged<bool>? onRequiredChanged;
  final ValueChanged<bool>? onReadyChanged;
  final ValueChanged<bool>? onViolationLockedChanged;

  const GigaticCandidateCamera({
    super.key,
    required this.sessionId,
    this.onRequiredChanged,
    this.onReadyChanged,
    this.onViolationLockedChanged,
  });

  @override
  State<GigaticCandidateCamera> createState() => _GigaticCandidateCameraState();
}

class _GigaticCandidateCameraState extends State<GigaticCandidateCamera> {
  final GlobalKey _previewKey = GlobalKey();
  final GigaticFaceDetector _faceDetector = GigaticFaceDetector();
  final GigaticProctoringService _proctoring = GigaticProctoringService();
  late final Stream<CbtSettingsModel> _settingsStream;

  Room? _room;
  VideoTrack? _track;
  Timer? _monitorTimer;
  bool _starting = false;
  bool _checkingFrame = false;
  bool _reporting = false;
  bool _requiredReported = false;
  bool _readyReported = false;
  bool? _lastEnabled;
  bool _violationLocked = false;
  bool _faceVerifiedAtStart = false;
  int _missingSamples = 0;
  DateTime? _missingSince;
  String? _error;
  String? _reportError;
  int? _lastFaceCount;

  @override
  void initState() {
    super.initState();
    _settingsStream = AppSettingsRepository().watchCbtSettings();
  }

  void _notifyRequired(bool required) {
    if (_requiredReported == required) return;
    _requiredReported = required;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onRequiredChanged?.call(required);
    });
  }

  void _notifyReady(bool ready) {
    if (_readyReported == ready) return;
    _readyReported = ready;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReadyChanged?.call(ready);
    });
  }

  Future<void> _start() async {
    if (_starting || _room != null || _violationLocked) return;
    if (!_faceDetector.isSupported) {
      setState(() {
        _error = 'Face verification is not supported on this device. Use the Lenora Android or iOS app for this supervised exam.';
      });
      _notifyReady(false);
      return;
    }

    setState(() {
      _starting = true;
      _error = null;
      _reportError = null;
    });
    _notifyReady(false);

    Room? room;
    try {
      final agree = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Camera monitoring required'),
          content: const Text(
            'This supervised exam requires your camera to remain active and your face to stay visible. Authorised exam administrators can view the live camera feed. Lenora does not record the feed. Face checks run on this device; temporary camera or lighting problems are not treated as proof of cheating.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel exam'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Agree and continue'),
            ),
          ],
        ),
      );

      if (agree != true) {
        if (mounted) {
          setState(() {
            _starting = false;
            _error = 'Camera consent is required. The supervised exam has not started.';
          });
        }
        return;
      }

      final response = await Supabase.instance.client.functions.invoke(
        'gigatic-cbt-proctoring',
        body: {'action': 'issue_livekit_token', 'session_id': widget.sessionId},
      );
      if (response.status < 200 || response.status >= 300 || response.data is! Map) {
        final data = response.data;
        final message = data is Map ? data['error']?.toString() : null;
        throw Exception(message ?? 'The secure camera service did not issue access.');
      }
      final data = Map<String, dynamic>.from(response.data as Map);
      room = Room();
      await room.connect(data['url'] as String, data['token'] as String);
      final localParticipant = room.localParticipant;
      if (localParticipant == null) {
        throw StateError('The camera participant could not be initialized.');
      }
      await localParticipant.setCameraEnabled(true);

      VideoTrack? localTrack;
      for (final publication in localParticipant.videoTrackPublications) {
        final publishedTrack = publication.track;
        if (publishedTrack is VideoTrack) {
          localTrack = publishedTrack;
          break;
        }
      }

      if (!mounted) {
        await room.disconnect();
        return;
      }
      setState(() {
        _room = room;
        _track = localTrack;
        _starting = false;
      });
      _monitorTimer?.cancel();
      _monitorTimer = Timer.periodic(
        const Duration(milliseconds: 1800),
        (_) => unawaited(_monitorCamera()),
      );
      await _monitorCamera();
    } catch (error) {
      await room?.disconnect();
      if (mounted) {
        setState(() {
          _starting = false;
          _room = null;
          _track = null;
          _error = 'Camera could not start: ${error.toString().replaceFirst('Exception: ', '')}';
        });
      }
      _notifyReady(false);
    }
  }

  Future<void> _monitorCamera() async {
    if (!mounted || _checkingFrame || _reporting || _violationLocked || _room == null) return;
    _checkingFrame = true;
    try {
      if (_track == null) {
        final participant = _room?.localParticipant;
        for (final publication in participant?.videoTrackPublications ?? const []) {
          final candidateTrack = publication.track;
          if (candidateTrack is VideoTrack) {
            if (mounted) setState(() => _track = candidateTrack);
            break;
          }
        }
      }

      var hasPublishedCamera = false;
      var cameraMuted = true;
      for (final publication in _room?.localParticipant?.videoTrackPublications ?? const []) {
        if (publication.track is VideoTrack) {
          hasPublishedCamera = true;
          cameraMuted = publication.muted;
          break;
        }
      }
      if (!hasPublishedCamera || cameraMuted) {
        _notifyReady(false);
        if (_faceVerifiedAtStart && mounted) {
          setState(() => _error = 'The camera feed stopped or was muted. Restore camera access to continue; this is treated as a technical interruption, not automatic proof of malpractice.');
        }
        return;
      }

      final boundaryContext = _previewKey.currentContext;
      final renderObject = boundaryContext?.findRenderObject();
      if (_track == null || renderObject is! RenderRepaintBoundary || !renderObject.hasSize) {
        return;
      }

      final ui.Image frame = await renderObject.toImage(pixelRatio: 2.0);
      final byteData = await frame.toByteData(format: ui.ImageByteFormat.png);
      frame.dispose();
      if (byteData == null) return;
      final Uint8List pngBytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );

      final decodedFrame = img.decodePng(pngBytes);
      if (decodedFrame == null || decodedFrame.width < 240 || decodedFrame.height < 120) {
        throw StateError('The camera preview frame is incomplete.');
      }
      var brightnessTotal = 0.0;
      var sampleCount = 0;
      final xStep = (decodedFrame.width ~/ 24).clamp(1, decodedFrame.width).toInt();
      final yStep = (decodedFrame.height ~/ 16).clamp(1, decodedFrame.height).toInt();
      for (var y = 0; y < decodedFrame.height; y += yStep) {
        for (var x = 0; x < decodedFrame.width; x += xStep) {
          final pixel = decodedFrame.getPixel(x, y);
          brightnessTotal += (pixel.r.toDouble() + pixel.g.toDouble() + pixel.b.toDouble()) / 3;
          sampleCount++;
        }
      }
      final meanBrightness = sampleCount == 0 ? 0 : brightnessTotal / sampleCount;
      if (meanBrightness < 12) {
        _missingSince = null;
        _missingSamples = 0;
        if (mounted) {
          setState(() {
            _error = 'Camera image is too dark or blank for reliable face checks. Improve the lighting and keep your face visible.';
          });
        }
        _notifyReady(false);
        return;
      }

      final faceCount = await _faceDetector.detectPng(pngBytes);
      if (!mounted || _violationLocked) return;
      _lastFaceCount = faceCount;
      if (_error != null) setState(() => _error = null);

      if (faceCount == 0) {
        // Initial calibration is not an incident: the candidate must first
        // place their face in view before the exam clock and enforcement start.
        if (!_faceVerifiedAtStart) {
          if (mounted) setState(() => _error = 'Position your face inside the camera frame to begin the exam.');
          return;
        }
        _missingSince ??= DateTime.now();
        _missingSamples += 1;
        final missingFor = DateTime.now().difference(_missingSince!);
        _notifyReady(false);
        if (mounted) setState(() {});
        // Require two consecutive clear-frame checks before enforcing.
        // A single dark/blurred frame is never enough to flag a candidate.
        if (_missingSamples >= 2 && missingFor >= const Duration(milliseconds: 1500)) {
          await _reportFaceAbsence(missingFor);
        }
      } else {
        _faceVerifiedAtStart = true;
        if (_missingSince != null || _missingSamples != 0) {
          setState(() {
            _missingSince = null;
            _missingSamples = 0;
          });
        }
        _notifyReady(true);
      }
    } catch (error) {
      // Detector/preview failures are technical faults, not malpractice.
      if (mounted) {
        setState(() {
          _error = 'Face verification is temporarily unavailable. Keep the camera open while Lenora retries.';
        });
        _notifyReady(false);
      }
    } finally {
      _checkingFrame = false;
    }
  }

  Future<void> _reportFaceAbsence([Duration? missingFor]) async {
    if (_reporting || _violationLocked || !mounted) return;
    setState(() {
      _reporting = true;
      _violationLocked = true;
      _reportError = null;
    });
    _monitorTimer?.cancel();
    _notifyReady(false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onViolationLockedChanged?.call(true);
    });

    try {
      final incidentId = await _proctoring.reportFaceAbsence(
        sessionId: widget.sessionId,
        evidence: {
          'face_count': _lastFaceCount ?? 0,
          'detection_source': 'livekit_preview_frame_mlkit',
          'missing_duration_seconds': missingFor == null ? 2 : missingFor.inMilliseconds / 1000,
          'consecutive_missing_checks': _missingSamples,
          'classification': 'suspected_malpractice',
        },
      );
      if (!mounted) return;
      await _stopCamera();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MalpracticeIncidentScreen(
            sessionId: widget.sessionId,
            incidentId: incidentId,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _reporting = false;
          _reportError = 'The incident could not reach the secure server. Your exam remains locked. Check your connection and retry.';
        });
      }
    }
  }

  Future<void> _stopCamera() async {
    _monitorTimer?.cancel();
    _monitorTimer = null;
    final room = _room;
    _room = null;
    _track = null;
    if (room != null) {
      try {
        await room.localParticipant?.setCameraEnabled(false);
      } catch (_) {}
      await room.disconnect();
    }
  }

  @override
  void dispose() {
    _monitorTimer?.cancel();
    final room = _room;
    if (room != null) {
      final participant = room.localParticipant;
      if (participant != null) {
        unawaited(participant.setCameraEnabled(false).then<void>((_) {}));
      }
      unawaited(room.disconnect());
    }
    unawaited(_faceDetector.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CbtSettingsModel>(
      stream: _settingsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          _notifyRequired(true);
          _notifyReady(false);
          return Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Could not verify Gigatic CBT settings. This supervised exam is locked until the connection is restored.', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          );
        }
        if (!snapshot.hasData) {
          _notifyRequired(true);
          _notifyReady(false);
          return const Card(
            margin: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Expanded(child: Text('Verifying supervised exam requirements…')),
                ],
              ),
            ),
          );
        }
        final enabled = snapshot.data!.gigaticCbtEnabled;
        _notifyRequired(enabled);
        if (!enabled) {
          _notifyReady(true);
          if (_lastEnabled == true) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() {
                _track = null;
                _faceVerifiedAtStart = false;
                _missingSince = null;
                _missingSamples = 0;
              });
              unawaited(_stopCamera());
            });
          }
          _lastEnabled = false;
          return const SizedBox.shrink();
        }
        _lastEnabled = true;
        _notifyReady(_room != null && _track != null && _faceVerifiedAtStart && !_violationLocked);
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.videocam_outlined),
                  SizedBox(width: 8),
                  Text('Gigatic camera supervision'),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Your camera and face verification must be active before you can answer exam questions.'),
              if (!_faceDetector.isSupported)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Supervised face verification is currently available in the Lenora Android and iOS apps. This exam cannot start in this browser.',
                    style: TextStyle(color: Colors.deepOrange),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _starting || !_faceDetector.isSupported ? null : _start,
                  child: _starting
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Enable camera and start supervised exam'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final missing = _missingSince != null;
    final missingSeconds = missing ? DateTime.now().difference(_missingSince!).inSeconds : 0;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.videocam, color: missing ? Colors.deepOrange : Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    missing ? 'Face not detected — keep your face visible' : 'Camera active · face verification running',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (_reporting) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 8),
            if (_track != null)
              RepaintBoundary(
                key: _previewKey,
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: VideoTrackRenderer(_track!),
                  ),
                ),
              )
            else
              const SizedBox(height: 70, child: Center(child: Text('Camera connected; starting video…'))),
            if (missing && !_violationLocked) ...[
              const SizedBox(height: 6),
              Text(
                'Face visibility warning: ${missingSeconds}s. Restore your face in the camera view.',
                style: const TextStyle(color: Colors.deepOrange),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            if (_reportError != null) ...[
              const SizedBox(height: 8),
              Text(_reportError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _reporting ? null : () => _reportFaceAbsence(),
                  child: const Text('Retry secure incident submission'),
                ),
              ),
            ],
            if (_violationLocked && _reportError == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Exam locked. Recording the incident and notifying administrators…'),
              ),
          ],
        ),
      ),
    );
  }
}
