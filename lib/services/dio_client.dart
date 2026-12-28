import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../utils/storage_service.dart';
import '../utils/api_error_handler.dart';
import '../utils/api_exception.dart';

class DioClient {
  DioClient._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(_LoggingInterceptor());
    _dio.interceptors.add(_AuthInterceptor());
  }

  static final DioClient instance = DioClient._internal();
  late final Dio _dio;

  Dio get dio => _dio;

  // ---------- Generic request methods ----------

  Future<Response> get(String path, {Map<String, dynamic>? query}) async {
    try {
      return await _dio.get(path, queryParameters: query);
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  Future<Response> post(String path, {dynamic data}) async {
    try {
      return await _dio.post(path, data: data);
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  Future<Response> put(String path, {dynamic data}) async {
    try {
      return await _dio.put(path, data: data);
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  Future<Response> delete(String path, {dynamic data}) async {
    try {
      return await _dio.delete(path, data: data);
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  Future<Response> postMultipart(
      String path, {
        required Map<String, dynamic> fields,
        Map<String, dynamic>? files,
      }) async {
    try {
      final formData = FormData();
      fields.forEach((key, value) {
        if (value != null) formData.fields.add(MapEntry(key, value.toString()));
      });

      if (files != null) {
        for (final entry in files.entries) {
          final filePath = entry.value;
          if (filePath is String && filePath.isNotEmpty) {
            formData.files.add(MapEntry(
              entry.key,
              await MultipartFile.fromFile(filePath,
                  filename: filePath.split('/').last),
            ));
          }
        }
      }

      return await _dio.post(path, data: formData);
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }

  // ---------- Download helper (PNG / PDF) ----------
  Future<Response<List<int>>> downloadBytes(String path) async {
    try {
      return await _dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
    } catch (e) {
      throw ApiErrorHandler.handle(e);
    }
  }
}

// -----------------------------------------------------------------
// Auth interceptor — adds Bearer token automatically
// -----------------------------------------------------------------
class _AuthInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = StorageService.token;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      // Optionally handle auto logout here
      // StorageService.clear();
      // Get.offAllNamed('/login');
    }
    handler.next(err);
  }
}

// -----------------------------------------------------------------
// Custom Logging Interceptor — full request/response logs
// -----------------------------------------------------------------
class _LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint('━━━━━━━━━━━━━━━ API REQUEST ━━━━━━━━━━━━━━━');
    debugPrint('➡️  [API URL]   : ${options.method} ${options.baseUrl}${options.path}');
    debugPrint('📨  [HEADERS]   : ${_maskedHeaders(options.headers)}');
    if (options.queryParameters.isNotEmpty) {
      debugPrint('🔍  [QUERY]     : ${options.queryParameters}');
    }
    if (options.data != null) {
      if (options.data is FormData) {
        final form = options.data as FormData;
        debugPrint('📦  [FORM FIELDS]: ${form.fields}');
        debugPrint('📎  [FORM FILES] : ${form.files.map((f) => f.key).toList()}');
      } else {
        debugPrint('📦  [BODY]      : ${options.data}');
      }
    }
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint('━━━━━━━━━━━━━ API RESPONSE ✅ ━━━━━━━━━━━━━');
    debugPrint('✅  [URL]       : ${response.requestOptions.method} ${response.requestOptions.path}');
    debugPrint('🔢  [STATUS]    : ${response.statusCode}');
    debugPrint('📥  [DATA]      : ${_pretty(response.data)}');
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint('━━━━━━━━━━━━━ API ERROR ❌ ━━━━━━━━━━━━━━━━');
    debugPrint('❌  [URL]       : ${err.requestOptions.method} ${err.requestOptions.path}');
    debugPrint('🔢  [STATUS]    : ${err.response?.statusCode}');
    debugPrint('📥  [ERROR]     : ${_pretty(err.response?.data ?? err.message)}');
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    handler.next(err);
  }

  String _maskedHeaders(Map<String, dynamic> headers) {
    final copy = Map<String, dynamic>.from(headers);
    if (copy.containsKey('Authorization')) {
      final token = copy['Authorization'].toString();
      if (token.length > 20) {
        copy['Authorization'] =
        '${token.substring(0, 15)}...${token.substring(token.length - 5)}';
      }
    }
    return copy.toString();
  }

  String _pretty(dynamic data) {
    if (data == null) return 'null';
    final s = data.toString();
    return s.length > 800 ? '${s.substring(0, 800)}...' : s;
  }
}