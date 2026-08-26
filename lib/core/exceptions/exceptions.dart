/// 錯誤分類。
///
/// 各後端（REST / Firebase / 本地儲存）各自把自家例外映射到此列舉，
/// 上層只認 [AppErrorType]，不認 `DioException`、`FirebaseException` 等實作型別。
enum AppErrorType {
  network,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  server,
  cancelled,
  parse,
  unknown,
}

/// 全專案統一的例外型別。
///
/// [message] 必須是可直接顯示給使用者的繁體中文，
/// 不得放入 stack trace、URL、SQL 或任何後端實作細節。
class AppException implements Exception {
  final String message;
  final String? code;
  final AppErrorType type;

  const AppException({
    required this.message,
    this.code,
    this.type = AppErrorType.unknown,
  });

  @override
  String toString() => 'AppException($type, code: $code): $message';
}
