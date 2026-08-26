/// 資料層對外的唯一回傳型別。
///
/// 資料層（Service）永遠回傳 `Result<T>`，不拋例外給上層；
/// Provider 以 [fold] 分支處理，UI 只會拿到 [Failure.message]。
sealed class Result<T> {
  const Result();

  /// 分支處理成功與失敗。
  R fold<R>({
    required R Function(T data) onSuccess,
    required R Function(String message, String? code) onFailure,
  }) {
    return switch (this) {
      Success<T>(:final data) => onSuccess(data),
      Failure<T>(:final message, :final code) => onFailure(message, code),
    };
  }

  bool get isSuccess => this is Success<T>;

  /// 成功時回傳資料，失敗時回傳 null。僅用於可忽略失敗的場合。
  T? get dataOrNull => switch (this) {
        Success<T>(:final data) => data,
        Failure<T>() => null,
      };
}

/// 操作成功，攜帶資料。
final class Success<T> extends Result<T> {
  final T data;

  const Success(this.data);
}

/// 操作失敗，攜帶可直接顯示給使用者的繁體中文訊息。
final class Failure<T> extends Result<T> {
  final String message;
  final String? code;

  const Failure({required this.message, this.code});
}
