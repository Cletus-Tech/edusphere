import '../utils/result.dart';

enum AppErrorType {
  network,
  authentication,
  permission,
  notFound,
  storage,
  validation,
  unknown,
}

class AppException implements Exception {
  final AppErrorType type;
  final String message;
  final Object? cause;

  const AppException(this.type, this.message, {this.cause});

  factory AppException.from(Object error) {
    final raw = error.toString().toLowerCase();
    if (raw.contains('invalid login credentials') || raw.contains('invalid_credentials') ||
        raw.contains('user not found') || raw.contains('not authenticated')) {
      return AppException(AppErrorType.authentication, friendlyErrorMessage(error), cause: error);
    }
    if (raw.contains('storage') || raw.contains('bucket') || raw.contains('object not found')) {
      return AppException(AppErrorType.storage, 'File upload/download failed. Please try again.', cause: error);
    }
    if (raw.contains('permission denied') || raw.contains('row-level security') ||
        raw.contains('not allowed') || raw.contains('statuscode: 403')) {
      return AppException(AppErrorType.permission, "You don't have permission to do that.", cause: error);
    }
    if (raw.contains('not found') || raw.contains('statuscode: 404')) {
      return AppException(AppErrorType.notFound, 'That item could not be found.', cause: error);
    }
    if (raw.contains('socketexception') || raw.contains('timeoutexception') ||
        raw.contains('network') || raw.contains('failed host lookup')) {
      return AppException(AppErrorType.network,
        'No internet connection. Please check your network and try again.', cause: error);
    }
    final detail = error.toString().replaceAll(RegExp(r'\\s+'), ' ').trim();
    final readable = detail.length > 240 ? '${detail.substring(0, 240)}…' : detail;
    return AppException(AppErrorType.unknown, readable.isEmpty ? friendlyErrorMessage(error) : readable, cause: error);
  }

  @override
  String toString() => message;
}

Result<T> resultFailureFrom<T>(Object error) => Result.failure(AppException.from(error).message);
