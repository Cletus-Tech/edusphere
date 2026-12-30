import 'dart:async';
import 'dart:typed_data';
import '../../core/enums/upload_status.dart';
import '../../core/utils/app_logger.dart';
import '../../core/utils/file_validator.dart';
import '../../core/utils/result.dart';
import '../../models/app_settings_models.dart';
import '../../models/upload_task_model.dart';
import '../../repositories/settings_repository.dart';
import '../../services/firebase/storage_service.dart';
import '../../repositories/upload_history_repository.dart';

/// The single reusable upload pipeline for Lenora.
///
/// Every feature that lets a user attach a file — course notes,
/// assignments, community media, avatars, certificates — should queue
/// through [UploadEngine.instance] rather than calling
/// `Supabase Storage`/`StorageService` directly. That gives every one of
/// those features, for free: live progress, pause/resume/cancel,
/// automatic retry-by-request, size/type validation against remote
/// [UploadSettingsModel] limits, duplicate detection, and a persisted
/// history — instead of each screen reimplementing a subset of this.
///
/// `StorageRepository`/`StorageService` still exist underneath and are
/// used by this engine to do the actual Supabase Storage upload call — no second copy
/// of upload logic, just a queue/control layer on top.
class UploadEngine {
  UploadEngine._();
  static final UploadEngine instance = UploadEngine._();

  final AppSettingsRepository _settingsRepository = AppSettingsRepository();
  final UploadHistoryRepository _historyRepository = UploadHistoryRepository();
  final StorageService _storage = StorageService();

  UploadSettingsModel _settings = const UploadSettingsModel();
  StreamSubscription<UploadSettingsModel>? _settingsSub;

  final Map<String, UploadTaskModel> _tasks = {};
  final Map<String, Uint8List> _pendingBytes = {};
  final List<String> _order = [];
  final Set<String> _cancelRequested = {};
  final Map<String, String> _sessionHashKeys = {}; // "storagePath:hash" -> taskId

  final _controller = StreamController<List<UploadTaskModel>>.broadcast();

  /// Starts listening for remote upload-limit changes. Call once at
  /// app startup, after Supabase initializes.
  void start() {
    _settingsSub ??= _settingsRepository.watchUploadSettings().listen(
      (settings) => _settings = settings,
      onError: (Object error, StackTrace stackTrace) {
        // Keep the upload queue alive with its last known safe settings if
        // the live settings stream briefly loses its backend connection.
        AppLogger.warning(
          'Upload settings stream unavailable; retaining the last known settings.',
          tag: 'upload_engine',
          error: error,
        );
        AppLogger.debug(stackTrace.toString(), tag: 'upload_engine');
      },
    );
  }

  void dispose() {
    _settingsSub?.cancel();
    _settingsSub = null;
  }

  Stream<List<UploadTaskModel>> watchTasks() => _controller.stream;

  List<UploadTaskModel> get tasks => _order.map((id) => _tasks[id]!).toList();

  /// Queues [file] for upload to [storagePath]. Validates size/type
  /// against the current [UploadSettingsModel], checks for a duplicate
  /// already queued this session (or already uploaded, unless
  /// [allowDuplicate] is true), then adds it to the queue and kicks off
  /// processing (respecting `maxConcurrentUploads`).
  Future<Result<UploadTaskModel>> enqueue({
    required Uint8List bytes,
    required String fileName,
    required String storagePath,
    required String uid,
    bool allowDuplicate = false,
  }) async {
    final validation = FileValidator.validate(bytes, fileName, _settings);
    if (validation case Failure(message: final msg)) {
      return Result.failure(msg);
    }

    final hash = FileValidator.hashOf(bytes);
    final dedupKey = '$storagePath:$hash';

    if (!allowDuplicate) {
      final existingId = _sessionHashKeys[dedupKey];
      if (existingId != null && _tasks[existingId] != null) {
        AppLogger.info('Duplicate upload skipped for $storagePath', tag: 'upload_engine');
        return Result.success(_tasks[existingId]!);
      }
      final priorUpload = await _historyRepository.findByHash(uid, hash);
      if (priorUpload != null) {
        return const Result.failure('You already uploaded this file.');
      }
    }

    final taskId = _historyRepository.newId();
    final task = UploadTaskModel(
      taskId: taskId,
      uid: uid,
      localPath: '',
      storagePath: storagePath,
      fileName: fileName,
      fileSizeBytes: bytes.length,
      mimeType: FileValidator.mimeTypeOf(fileName),
      fileHash: hash,
      createdAt: DateTime.now(),
    );

    _tasks[taskId] = task;
    _pendingBytes[taskId] = bytes;
    _order.add(taskId);
    _sessionHashKeys[dedupKey] = taskId;
    _emit();

    unawaited(_processQueue());
    return Result.success(task);
  }

  void pause(String taskId) {
    // Supabase Storage uploads are not resumable through the Flutter SDK.
    // A queued task can be paused; an in-flight request is allowed to finish.
    final task = _tasks[taskId];
    if (task != null && task.status == UploadStatus.queued) {
      _update(taskId, (t) => t.copyWith(status: UploadStatus.paused));
    }
  }

  void resume(String taskId) {
    // Resume a paused queued task.
    if (_tasks[taskId]?.status == UploadStatus.paused) {
      _update(taskId, (t) => t.copyWith(status: UploadStatus.queued));
    }
    unawaited(_processQueue());
  }

  Future<void> cancel(String taskId) async {
    final task = _tasks[taskId];
    if (task == null || task.status.isTerminal) return;
    if (task.status == UploadStatus.uploading) {
      _cancelRequested.add(taskId);
    } else {
      _update(taskId, (t) => t.copyWith(status: UploadStatus.cancelled));
    }
    unawaited(_processQueue());
  }

  /// Re-queues a failed or cancelled upload using bytes retained in memory.
  Future<void> retry(String taskId) async {
    final task = _tasks[taskId];
    if (task == null ||
        (task.status != UploadStatus.failed &&
            task.status != UploadStatus.cancelled)) {
      return;
    }
    _update(
      taskId,
      (t) => t.copyWith(
        status: UploadStatus.queued,
        progress: 0,
        retryCount: t.retryCount + 1,
      ),
    );
    unawaited(_processQueue());
  }

  void clearCompleted() {
    _order.removeWhere((id) => _tasks[id]?.status.isTerminal ?? true);
    _tasks.removeWhere((_, t) => t.status.isTerminal);
    _pendingBytes.removeWhere((id, _) => !_tasks.containsKey(id));
    _emit();
  }

  Future<void> _processQueue() async {
    final activeCount = _tasks.values.where((t) => t.status == UploadStatus.uploading).length;
    var slotsAvailable = _settings.maxConcurrentUploads - activeCount;
    if (slotsAvailable <= 0) return;

    for (final id in List<String>.from(_order)) {
      if (slotsAvailable <= 0) break;
      final task = _tasks[id];
      if (task == null || task.status != UploadStatus.queued) continue;
      slotsAvailable--;
      unawaited(_upload(task));
    }
  }

  Future<void> _upload(UploadTaskModel task) async {
    _update(task.taskId, (t) => t.copyWith(status: UploadStatus.uploading));

    try {
      final bytes = _pendingBytes[task.taskId];
      if (bytes == null) throw StateError('The selected file is no longer available. Select it again to retry.');
      final result = await _storage.uploadFile(
        path: task.storagePath,
        bytes: bytes,
        fileName: task.fileName,
        settings: _settings,
        onProgress: (progress) => _update(task.taskId, (t) => t.copyWith(progress: progress)),
      );
      if (result case Failure(message: final message)) throw Exception(message);
      final url = (result as Success<String>).data;
      if (_cancelRequested.remove(task.taskId)) {
        await _storage.deleteFile(task.storagePath);
        _update(task.taskId, (t) => t.copyWith(status: UploadStatus.cancelled));
        return;
      }

      _pendingBytes.remove(task.taskId);
      _update(
        task.taskId,
        (t) => t.copyWith(
          status: UploadStatus.success,
          progress: 1.0,
          downloadUrl: url,
          completedAt: DateTime.now(),
        ),
      );
      AppLogger.info('Upload succeeded: ${task.storagePath}', tag: 'upload_engine');
    } catch (e) {
      final wasCancelled = _cancelRequested.remove(task.taskId);
      _update(
        task.taskId,
        (t) => t.copyWith(
          status: wasCancelled ? UploadStatus.cancelled : UploadStatus.failed,
          errorMessage: wasCancelled ? null : "Upload failed. You can retry when you're ready.",
        ),
      );
      AppLogger.error('Upload failed: ${task.storagePath}', tag: 'upload_engine', error: e);
    } finally {
      final finalTask = _tasks[task.taskId];
      if (finalTask != null && finalTask.status.isTerminal) {
        unawaited(_historyRepository.save(finalTask));
      }
      unawaited(_processQueue());
    }
  }

  void _update(String taskId, UploadTaskModel Function(UploadTaskModel) transform) {
    final current = _tasks[taskId];
    if (current == null) return;
    _tasks[taskId] = transform(current);
    _emit();
  }

  void _emit() {
    if (_controller.hasListener) _controller.add(tasks);
  }
}
