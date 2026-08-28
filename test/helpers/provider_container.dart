import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;

/// 建立測試用的 [ProviderContainer]。
///
/// **一定要關掉 retry** —— Riverpod 3 預設會自動重試失敗的 provider，
/// 不關的話 `await container.read(p.future)` 在失敗情境永不返回，測試會掛到 timeout。
///
/// [ProviderContainer.test] 會自行註冊 tearDown 釋放，呼叫端不必再寫 `addTearDown`。
ProviderContainer createContainer({List<Override> overrides = const []}) {
  return ProviderContainer.test(
    overrides: overrides,
    retry: (retryCount, error) => null,
  );
}

/// 掛一個空監聽，讓 autoDispose 的 provider 在 `await` 期間不被釋放。
///
/// 本專案的 provider 幾乎都是 autoDispose；只用 `container.read` 讀取時沒有任何監聽者，
/// 非同步等待的空檔會被回收，後續斷言就會讀到重新建立的另一份狀態。
void keepAlive<T>(ProviderContainer container, ProviderListenable<T> provider) {
  container.listen<T>(provider, (_, _) {});
}
