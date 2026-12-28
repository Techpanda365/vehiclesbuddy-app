import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Response, FormData, MultipartFile;

import '../app/config.dart';
import 'storage.dart';

/// Backend har jagah yahi format bhejta hai:
///   { success, message, data, meta?, errors? }
class ApiResult<T> {
  final T data;
  final String message;
  final Map<String, dynamic> meta;
  ApiResult(this.data, this.message, this.meta);

  int get currentPage => (meta['current_page'] as num?)?.toInt() ?? 1;
  int get lastPage => (meta['last_page'] as num?)?.toInt() ?? 1;
  bool get hasMore => currentPage < lastPage;
}

class ApiException implements Exception {
  final String message;
  final int? status;
  final Map<String, dynamic> errors;
  ApiException(this.message, {this.status, this.errors = const {}});

  /// Field ka pehla error (form ke neeche dikhane ke liye)
  String? field(String key) {
    final v = errors[key];
    if (v is List && v.isNotEmpty) return v.first.toString();
    if (v is String) return v;
    return null;
  }

  bool get isNetwork => status == null;

  /// 402 = ye feature Premium mein hai (app paywall dikhata hai)
  bool get needsPremium => status == 402;

  @override
  String toString() => message;
}

class Api {
  Api._() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBase,
      connectTimeout: AppConfig.timeout,
      receiveTimeout: AppConfig.timeout,
      sendTimeout: const Duration(seconds: 90), // photo upload
      headers: {'Accept': 'application/json'},
    ));
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        final t = Store.token;
        if (t != null && t.isNotEmpty) o.headers['Authorization'] = 'Bearer $t';
        o.extra['_t0'] = DateTime.now().millisecondsSinceEpoch;
        if (_log) ApiLog.request(o);
        h.next(o);
      },
      onResponse: (r, h) {
        if (_log) ApiLog.response(r);
        h.next(r);
      },
      onError: (e, h) {
        if (_log) ApiLog.error(e);
        h.next(e);
      },
    ));
  }

  /// config.dart > apiDebugLog. Release build mein hamesha band.
  static bool get _log => AppConfig.apiDebugLog && !kReleaseMode;

  static final Api I = Api._();
  late final Dio _dio;

  /// 401 aane par app logout karke login par bhej deta hai (main.dart mein set hota hai)
  static VoidCallback? onUnauthorized;
  static bool _handling401 = false;

  // ------------------------------------------------------------------ verbs

  Future<ApiResult<dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _run(() => _dio.get(path, queryParameters: _clean(query)));

  Future<ApiResult<dynamic>> post(String path, {Object? data}) => _run(() => _dio.post(path, data: data));

  Future<ApiResult<dynamic>> put(String path, {Object? data}) => _run(() => _dio.put(path, data: data));

  Future<ApiResult<dynamic>> patch(String path, {Object? data}) => _run(() => _dio.patch(path, data: data));

  Future<ApiResult<dynamic>> delete(String path, {Object? data, Map<String, dynamic>? query}) =>
      _run(() => _dio.delete(path, data: data, queryParameters: _clean(query)));

  /// Multipart (photo/receipt/document files). `files`: field -> path ya List<path>
  Future<ApiResult<dynamic>> multipart(
    String path, {
    Map<String, dynamic> fields = const {},
    Map<String, dynamic> files = const {},
  }) async {
    final form = FormData();
    void addField(String k, dynamic v) {
      if (v == null) return;
      if (v is bool) {
        form.fields.add(MapEntry(k, v ? '1' : '0'));
      } else if (v is List) {
        for (final x in v) {
          addField('$k[]', x);
        }
      } else if (v is Map) {
        v.forEach((kk, vv) => addField('$k[$kk]', vv));
      } else {
        form.fields.add(MapEntry(k, v.toString()));
      }
    }

    fields.forEach(addField);
    for (final e in files.entries) {
      final list = e.value is List ? (e.value as List) : [e.value];
      for (final p in list) {
        if (p is String && p.isNotEmpty) {
          form.files.add(MapEntry(
            e.value is List ? '${e.key}[]' : e.key,
            await MultipartFile.fromFile(p, filename: p.split(Platform.pathSeparator).last),
          ));
        }
      }
    }
    return _run(() => _dio.post(path, data: form));
  }

  /// PNG/PDF/document file ke bytes (token ke saath)
  Future<List<int>> bytes(String pathOrUrl) async {
    try {
      final r = await _dio.get<List<int>>(pathOrUrl, options: Options(responseType: ResponseType.bytes));
      return r.data ?? [];
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  // ------------------------------------------------------------------ internals

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    final m = Map<String, dynamic>.from(q)..removeWhere((k, v) => v == null || v == '');
    return m.map((k, v) => MapEntry(k, v is bool ? (v ? 1 : 0) : v));
  }

  Future<ApiResult<dynamic>> _run(Future<Response> Function() call) async {
    try {
      final r = await call();
      final body = r.data;
      if (body is Map) {
        final m = Map<String, dynamic>.from(body);
        if (m['success'] == false) {
          throw ApiException(m['message']?.toString() ?? 'Something went wrong', status: r.statusCode);
        }
        return ApiResult(
          m['data'],
          m['message']?.toString() ?? '',
          m['meta'] is Map ? Map<String, dynamic>.from(m['meta']) : {},
        );
      }
      return ApiResult(body, '', {});
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  ApiException _toException(DioException e) {
    final status = e.response?.statusCode;
    final body = e.response?.data;

    if (status == 401 && Store.isLoggedIn && !_handling401) {
      _handling401 = true;
      Future.microtask(() {
        onUnauthorized?.call();
        Future.delayed(const Duration(seconds: 2), () => _handling401 = false);
      });
    }

    if (body is Map) {
      final m = Map<String, dynamic>.from(body);
      return ApiException(
        m['message']?.toString() ?? 'Something went wrong',
        status: status,
        errors: m['errors'] is Map ? Map<String, dynamic>.from(m['errors']) : {},
      );
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return ApiException('The server is taking too long. Check your internet and try again.');
      case DioExceptionType.connectionError:
        return ApiException('No internet connection. Please check and try again.');
      default:
        return ApiException(status != null ? 'Server error ($status). Please try again.' : 'Could not reach the server.',
            status: status);
    }
  }
}

/// Chhota helper: Get.snackbar ki jagah ek jaisa toast
void toast(String message, {bool error = false}) {
  final ctx = Get.context;
  if (ctx == null) return;
  ScaffoldMessenger.of(ctx)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message.tr), // server ka message bhi translate ho jata hai agar file mein ho
      backgroundColor: error ? const Color(0xFFB4262B) : null,
      duration: Duration(milliseconds: error ? 3500 : 2200),
    ));
}

/// Private files (documents) ke liye headers — Image.network / CachedNetworkImage mein
Map<String, String> authHeaders() => {
      'Accept': '*/*',
      if (Store.token != null) 'Authorization': 'Bearer ${Store.token}',
    };


/// API debug log (config.dart > apiDebugLog). Logcat / debug console mein:
///   ┌── POST https://vehiclesbuddy.com/api/auth/verify-otp
///   │ Headers: {...}  (token poora dikhta hai)
///   │ Body: {...}
///   └── 200 OK · 312 ms · Response: {...}
class ApiLog {
  ApiLog._();
  static const _enc = JsonEncoder.withIndent('  ');

  static String _fmt(dynamic v) {
    if (v == null) return '—';
    String s;
    if (v is FormData) {
      s = 'FormData fields: ${v.fields.map((e) => '${e.key}=${e.value}').join(', ')}'
          '${v.files.isEmpty ? '' : ' · files: ${v.files.map((e) => '${e.key}=${e.value.filename} (${e.value.length} bytes)').join(', ')}'}';
    } else if (v is Map || v is List) {
      try {
        s = _enc.convert(v);
      } catch (_) {
        s = '$v';
      }
    } else {
      s = '$v';
    }
    final max = AppConfig.apiDebugMaxChars;
    return s.length > max ? '${s.substring(0, max)}… (+${s.length - max} chars)' : s;
  }

  static void _print(String block) {
    // debugPrint lambi line kaat deta hai; har line alag
    for (final line in block.split('\n')) {
      debugPrint(line);
    }
  }

  static void request(RequestOptions o) {
    _print([
      '┌── ➡️ ${o.method} ${o.uri}',
      '│ Headers: ${_fmt(o.headers)}',
      if (o.queryParameters.isNotEmpty) '│ Query: ${_fmt(o.queryParameters)}',
      if (o.data != null) '│ Body: ${_fmt(o.data)}',
      '└──',
    ].join('\n'));
  }

  static int _ms(RequestOptions o) {
    final t0 = o.extra['_t0'];
    return t0 is int ? DateTime.now().millisecondsSinceEpoch - t0 : -1;
  }

  static void response(Response r) {
    _print([
      '┌── ✅ ${r.statusCode} ${r.requestOptions.method} ${r.requestOptions.uri} · ${_ms(r.requestOptions)} ms',
      '│ Response: ${_fmt(r.data)}',
      '└──',
    ].join('\n'));
  }

  static void error(DioException e) {
    final r = e.response;
    _print([
      '┌── ❌ ${r?.statusCode ?? e.type.name} ${e.requestOptions.method} ${e.requestOptions.uri} · ${_ms(e.requestOptions)} ms',
      if (r == null) '│ Error: ${e.message ?? e.error}',
      if (r != null) '│ Response: ${_fmt(r.data)}',
      '└──',
    ].join('\n'));
  }
}
