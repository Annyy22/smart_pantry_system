import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Executes an authenticated mutation once, refreshing the Supabase session
/// only when it is stale or the server explicitly reports an expired JWT.
class AuthenticatedMutationExecutor {
  const AuthenticatedMutationExecutor();

  Future<T> run<T>({
    required Future<bool> Function() ensureFreshSession,
    required Future<bool> Function() refreshAfterJwtRejection,
    required Future<T> Function() action,
  }) async {
    if (!await ensureFreshSession()) {
      throw const AuthException(
        'Your session has expired. Please sign in again.',
      );
    }

    try {
      return await action();
    } catch (error) {
      if (!_isExpiredJwtError(error)) rethrow;

      if (!await refreshAfterJwtRejection()) {
        throw const AuthException(
          'Your session has expired. Please sign in again.',
        );
      }

      // Retry exactly once. A second failure is returned to the caller.
      return await action();
    }
  }

  @visibleForTesting
  static bool isExpiredJwtError(Object error) =>
      _isExpiredJwtError(error);

  static bool _isExpiredJwtError(Object error) {
    if (error is FunctionException && error.status == 401) {
      return true;
    }

    if (error is PostgrestException &&
        error.code?.toUpperCase() == 'PGRST301') {
      return true;
    }

    final message = error.toString().toLowerCase();

    return message.contains('jwt expired') ||
        message.contains('token expired') ||
        message.contains('pgrst301');
  }
}