import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/core/exceptions/exceptions.dart';

/// 全專案唯一的 dio 封裝。
///
/// 職責僅限於：發出 HTTP 請求、把 [DioException] 映射為 [AppException]。
/// **不做** JSON 解析、**不做** `Result` 包裝 —— 那是資料層（Service）的責任。
class ApiClient {
  final Dio _dio;

  ApiClient({
    required String baseUrl,
    Duration timeout = const Duration(seconds: 20),
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: timeout,
            receiveTimeout: timeout,
          ),
        );

  /// 供外部掛載自訂攔截器（Auth、Retry、Log）。
  Interceptors get interceptors => _dio.interceptors;

  Future<Response> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) =>
      _request(
        () => _dio.get(path, queryParameters: query, cancelToken: cancelToken),
      );

  Future<Response> post(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) =>
      _request(() => _dio.post(path, data: data, cancelToken: cancelToken));

  Future<Response> put(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) =>
      _request(() => _dio.put(path, data: data, cancelToken: cancelToken));

  Future<Response> delete(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) =>
      _request(() => _dio.delete(path, data: data, cancelToken: cancelToken));

  Future<Response> _request(Future<Response> Function() send) async {
    try {
      return await send();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// 把 dio 的例外統一映射為 [AppException]，訊息為繁體中文。
  AppException _mapError(DioException e) {
    final status = e.response?.statusCode;

    if (e.type == DioExceptionType.cancel) {
      return const AppException(
        message: '請求已取消',
        type: AppErrorType.cancelled,
      );
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return const AppException(
        message: '連線逾時，請稍後再試',
        type: AppErrorType.timeout,
      );
    }
    if (e.type == DioExceptionType.connectionError) {
      return const AppException(
        message: '網路連線異常，請檢查網路狀態',
        type: AppErrorType.network,
      );
    }

    return switch (status) {
      401 => const AppException(
          message: '登入已過期，請重新登入',
          code: '401',
          type: AppErrorType.unauthorized,
        ),
      403 => const AppException(
          message: '沒有權限執行此操作',
          code: '403',
          type: AppErrorType.forbidden,
        ),
      404 => const AppException(
          message: '找不到資料',
          code: '404',
          type: AppErrorType.notFound,
        ),
      final s when s != null && s >= 500 => AppException(
          message: '伺服器發生錯誤，請稍後再試',
          code: '$s',
          type: AppErrorType.server,
        ),
      _ => AppException(message: '連線失敗，請稍後再試', code: status?.toString()),
    };
  }
}

/// baseUrl 由各專案的環境設定提供，於 main.dart 以 override 注入。
final apiClientProvider = Provider<ApiClient>((ref) {
  throw UnimplementedError('請在 main.dart 的 ProviderScope overrides 注入 apiClientProvider');
});
