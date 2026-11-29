import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ApiClient — Dio-backed HTTP client
//
// Mirrors src/lib/api.ts:
//   apiGet()    → client.get()
//   apiPost()   → client.post()
//   apiPut()    → client.put()
//   apiDelete() → client.delete()
//
// Base URL is configurable from Settings (persisted to SharedPreferences).
// Default: http://localhost:8000
// ─────────────────────────────────────────────────────────────────────────────

const _kBaseUrlKey = 'api_base_url';
const _kDefaultBaseUrl = 'http://localhost:8000';

class ApiClient {
  late final Dio _dio;

  ApiClient(String baseUrl) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.addAll([
      _TimingInterceptor(),
      _ErrorInterceptor(),
      LogInterceptor(requestBody: false, responseBody: false, error: true),
    ]);
  }

  Dio get dio => _dio;

  // ── REST helpers — mirror api.ts ───────────────────────────────────────────

  Future<T> get<T>(String path, {Map<String, dynamic>? params}) async {
    final resp = await _unwrap(_dio.get<T>(path, queryParameters: params));
    return resp.data as T;
  }

  Future<T> post<T>(String path, {Object? body, Options? options}) async {
    final resp = await _unwrap(
      _dio.post<T>(path, data: body, options: options),
    );
    return resp.data as T;
  }

  Future<T> put<T>(String path, {Object? body}) async {
    final resp = await _unwrap(_dio.put<T>(path, data: body));
    return resp.data as T;
  }

  Future<void> delete(String path, {Map<String, dynamic>? params}) async {
    await _unwrap(_dio.delete(path, queryParameters: params));
  }

  /// HTTP error responses surface as the [ApiError] the interceptor built,
  /// not the [DioException] wrapping it — otherwise every `on ApiError catch`
  /// at a call site silently never matches, and a plain 404 ("not in the
  /// library") becomes a provider error that Riverpod retries for ~38 s.
  /// Transport failures (timeouts, refused connections) stay [DioException].
  static Future<Response<T>> _unwrap<T>(Future<Response<T>> request) async {
    try {
      return await request;
    } on DioException catch (e) {
      final inner = e.error;
      if (inner is ApiError) Error.throwWithStackTrace(inner, e.stackTrace);
      rethrow;
    }
  }

  // ── SSE streaming ─────────────────────────────────────────────────────────
  //
  // Provides a reconnecting SSE stream. On disconnect, retries after 2s.
  // Usage:
  //   client.sseStream('/api/v1/torrent/status/<id>/events').listen((data) {
  //     final status = PlayerStatus.fromJson(jsonDecode(data));
  //   });

  Stream<String> sseStream(String path) async* {
    while (true) {
      try {
        final resp = await _dio.get<ResponseBody>(
          path,
          options: Options(
            responseType: ResponseType.stream,
            receiveTimeout: const Duration(days: 1),
            headers: {'Accept': 'text/event-stream'},
          ),
        );

        final stream = resp.data!.stream;
        StringBuffer buffer = StringBuffer();

        await for (final chunk in stream) {
          buffer.write(utf8.decode(chunk));
          final text = buffer.toString();
          final lines = text.split('\n');

          // Keep last partial line in buffer
          buffer.clear();
          buffer.write(lines.last);

          for (var i = 0; i < lines.length - 1; i++) {
            final line = lines[i].trim();
            if (line.startsWith('data: ')) {
              yield line.substring(6);
            }
          }
        }
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel) {
          return; // cancelled intentionally
        }
        // Network error — reconnect after backoff
        await Future.delayed(const Duration(seconds: 2));
      } catch (_) {
        await Future.delayed(const Duration(seconds: 2));
      }
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ApiError — mirrors src/lib/api.ts ApiError class
// ─────────────────────────────────────────────────────────────────────────────

class ApiError implements Exception {
  final int statusCode;
  final String message;

  /// Machine-readable reason when the backend sends `detail: {code, message}`
  /// (e.g. `content_blocked`, `subscription_required`, `not_configured`).
  final String? code;

  const ApiError(this.statusCode, this.message, {this.code});

  @override
  String toString() => 'ApiError($statusCode): $message';

  bool get isNotFound => statusCode == 404;
  bool get isUnauthorized => statusCode == 401;
  bool get isRateLimited => statusCode == 429;
  bool get isServerError => statusCode >= 500;
}

// ─────────────────────────────────────────────────────────────────────────────
// _TimingInterceptor — one logcat line per request start and end, release too
//
// Dio's LogInterceptor only prints in debug builds, so a release build on the
// TV kept no record of when a request actually left the app. `adb logcat -s
// flutter` shows these. Each line carries the epoch-ms of the event itself,
// because debugPrint throttles and logcat's own timestamp can lag behind it.
// The start line is what separates "sent late" from "served late".
// ─────────────────────────────────────────────────────────────────────────────

class _TimingInterceptor extends Interceptor {
  static const _startKey = 'warp_t0';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final now = DateTime.now().millisecondsSinceEpoch;
    options.extra[_startKey] = now;
    debugPrint('[http] $now -> ${options.method} ${options.uri.path}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint(
      '[http] ${_end(response.requestOptions)} <- ${response.statusCode}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final outcome = err.response?.statusCode?.toString() ?? err.type.name;
    debugPrint('[http] ${_end(err.requestOptions)} xx $outcome');
    handler.next(err);
  }

  String _end(RequestOptions o) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final t0 = o.extra[_startKey] as int?;
    final took = t0 == null ? '?' : '${now - t0}';
    return '$now ${o.method} ${o.uri.path} ${took}ms';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _ErrorInterceptor — converts Dio HTTP errors to ApiError
// ─────────────────────────────────────────────────────────────────────────────

class _ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final response = err.response;
    if (response != null) {
      final (message, code) = _extractDetail(response.data);
      handler.reject(
        DioException(
          requestOptions: err.requestOptions,
          response: response,
          type: err.type,
          error: ApiError(response.statusCode ?? 0, message, code: code),
        ),
      );
    } else {
      handler.next(err);
    }
  }

  (String, String?) _extractDetail(dynamic data) {
    if (data is Map) {
      final detail = data['detail'];
      if (detail is Map) {
        return (
          detail['message']?.toString() ?? 'Unknown error',
          detail['code']?.toString(),
        );
      }
      return (detail?.toString() ?? 'Unknown error', null);
    }
    if (data is String) return (data, null);
    return ('Unknown error', null);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Riverpod providers
// ─────────────────────────────────────────────────────────────────────────────

// Base URL — loaded from SharedPreferences, overridden at startup in main.dart
final apiBaseUrlProvider = NotifierProvider<ApiBaseUrlNotifier, String>(
  ApiBaseUrlNotifier.new,
);

class ApiBaseUrlNotifier extends Notifier<String> {
  final String _initial;
  ApiBaseUrlNotifier([this._initial = _kDefaultBaseUrl]);

  @override
  String build() => _initial;

  void update(String url) => state = url;
}

// ApiClient singleton — recreated when baseUrl changes
final apiClientProvider = Provider<ApiClient>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  return ApiClient(baseUrl);
});

// Helper to load saved base URL on app startup
Future<String> loadSavedBaseUrl() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_kBaseUrlKey) ?? _kDefaultBaseUrl;
}

Future<void> saveBaseUrl(String url) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kBaseUrlKey, url);
}
