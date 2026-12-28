import 'package:dio/dio.dart';
import 'api_exception.dart';

class ApiErrorHandler {
  static ApiException handle(dynamic error) {
    if (error is ApiException) return error;

    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return ApiException('Connection timed out. Please try again.');

        case DioExceptionType.connectionError:
          return ApiException('Network error. Please check your internet.');

        case DioExceptionType.badCertificate:
          return ApiException('Security certificate error.');

        case DioExceptionType.cancel:
          return ApiException('Request was cancelled.');

        case DioExceptionType.unknown:
          return ApiException('Something went wrong. Please try again.');

        case DioExceptionType.badResponse:
          final status = error.response?.statusCode;
          final data = error.response?.data;

          String msg = 'Something went wrong.';

          if (data is Map) {
            // Laravel validation errors
            if (data['message'] != null && data['message'] is String) {
              msg = data['message'];
            }
            if (data['errors'] != null && data['errors'] is Map) {
              final errors = data['errors'] as Map;
              if (errors.isNotEmpty) {
                final firstKey = errors.keys.first;
                final firstVal = errors[firstKey];
                if (firstVal is List && firstVal.isNotEmpty) {
                  msg = firstVal.first.toString();
                } else if (firstVal is String) {
                  msg = firstVal;
                }
              }
            }
          }

          if (status == 401) {
            return ApiException('Session expired. Please login again.',
                statusCode: 401);
          }
          if (status == 403) {
            return ApiException('You are not allowed to perform this action.',
                statusCode: 403);
          }
          if (status == 404) {
            return ApiException('Resource not found.', statusCode: 404);
          }
          if (status == 422) {
            return ApiException(msg, statusCode: 422);
          }
          if (status != null && status >= 500) {
            // Duplicate entry / integrity constraint ko friendly banao
            final raw = data is Map ? data['message']?.toString() ?? '' : '';
            if (raw.contains('Duplicate entry') || raw.contains('Integrity constraint')) {
              return ApiException(
                'This vehicle is already added. Please use a different registration number.',
                statusCode: status,
              );
            }
            if (raw.contains('SQLSTATE')) {
              return ApiException(
                'Server database error. Please try again or contact support.',
                statusCode: status,
              );
            }
            return ApiException('Server error. Please try later.',
                statusCode: status);
          }
          return ApiException(msg, statusCode: status);
        case DioExceptionType.transformTimeout:
          // TODO: Handle this case.
          throw UnimplementedError();
      }
    }

    return ApiException('Unexpected error occurred.');
  }
}