/// 環境設定。
///
/// 這裡只放「環境會變、程式碼不變」的值；業務常數不放在此處。
abstract final class AppConfig {
  /// 後端 API 根位址（DummyJSON 公開 API，無需任何驗證標頭）。
  static const String baseUrl = 'https://dummyjson.com';

  /// 連線與接收逾時。
  static const Duration timeout = Duration(seconds: 20);
}
