import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_query.dart';

/// 打字後多久才真的發出請求。
const Duration _debounceDuration = Duration(milliseconds: 400);

/// 商品列表的查詢條件（關鍵字與分類）。
///
/// 條件刻意獨立於商品資料之外：首次載入失敗時商品的 `AsyncValue.value` 是 `null`，
/// 條件若併進商品狀態裡，搜尋框的字與亮著的 chip 會一起消失，
/// 使用者連「改條件重試」都做不到。
///
/// **互斥規則集中在這一層** —— 每個 setter 都建立全新的 [ProductQuery]
/// 而不是 `copyWith`，因此 UI 不論從哪個入口呼叫，都不可能組出
/// 「同時有關鍵字與分類」的非法條件（後端沒有這種端點）。
class ProductQueryNotifier extends Notifier<ProductQuery> {
  Timer? _debounceTimer;

  @override
  ProductQuery build() {
    ref.onDispose(_cancelDebounce);
    return const ProductQuery();
  }

  /// 搜尋框每次輸入都呼叫這個，內建 debounce ——
  /// **UI 端不要再自己包一層 `Timer`**。
  void setKeyword(String value) {
    _cancelDebounce();
    _debounceTimer = Timer(_debounceDuration, () => _applyKeyword(value));
  }

  /// 按下鍵盤送出鍵時呼叫，不等 debounce 立即生效。
  void submitKeyword(String value) {
    _cancelDebounce();
    _applyKeyword(value);
  }

  /// 選取分類；`null` 代表「全部」。
  ///
  /// 必須先取消尚未觸發的 debounce，否則 400ms 後才觸發的舊關鍵字會蓋掉這次選取。
  void selectCategory(String? slug) {
    _cancelDebounce();
    state = ProductQuery(categorySlug: slug);
  }

  /// 清空所有條件，回到「全部商品」。
  void clear() {
    _cancelDebounce();
    state = const ProductQuery();
  }

  void _applyKeyword(String value) {
    state = ProductQuery(keyword: value.trim());
  }

  void _cancelDebounce() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }
}

final productQueryProvider =
    NotifierProvider.autoDispose<ProductQueryNotifier, ProductQuery>(
  ProductQueryNotifier.new,
);
