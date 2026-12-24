import 'package:dio/dio.dart';

import '../../../../core/error/failure.dart';

/// A failed request to the CI server → the [Failure] to show: the server's
/// own message when it sent one (`{"error": {"message": …}}`).
Failure ciFailureOf(Object error, String what) {
  if (error is! DioException) {
    return error is FormatException
        ? ParseFailure('$what: ${error.message}', cause: error)
        : UnexpectedFailure('$what: $error', cause: error);
  }
  final response = error.response;
  final said = switch (response?.data) {
    {'error': {'message': final String message}} => message,
    _ => null,
  };
  final message = said ?? error.message ?? '$what failed';
  return switch (response?.statusCode) {
    401 || 403 => AuthFailure(message, cause: error),
    404 => NotFoundFailure(message, cause: error),
    null => NetworkFailure(message, cause: error),
    _ => NetworkFailure(message, cause: error),
  };
}
