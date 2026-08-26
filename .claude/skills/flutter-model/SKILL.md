---
name: flutter-model
description: "手寫 Flutter 資料模型（不使用 codegen）。Use when: 建立 model、資料類別、data class、fromJson、toJson、copyWith、序列化、反序列化、解析 API 回應、定義資料結構、新增欄位。"
---

# 手寫資料模型

檔案位置與命名見專案 `docs/architecture.md` 的命名對照表。

## 核心規則

1. plain class：`final` 欄位 + 建構子 + `fromJson` / `toJson` / `copyWith`。
2. 所有欄位 `final`，不提供 setter。
3. 可為 null 的欄位宣告成 `Type?`，**建構子不給預設值** —— `null` 本身就是語意。
4. 非 null 欄位在建構子用 `required`。
5. 日期欄位在 JSON 進出一律 ISO 8601（`DateTime.parse` / `toIso8601String`）。
6. `fromJson` 內每個取值都要顯式轉型（`json['id'] as String`），不依賴隱式推斷。
7. `copyWith` 每個參數都是 nullable，內部用 `?? this.x`。
8. `==` / `hashCode` **只在確實需要值比較時**才手寫 —— 例如放進 `Set`、當 `Map` key、或 provider 要靠它判斷是否重建。

## 完整範例

```dart
class Notice {
  final String id;
  final String title;
  final String content;
  final DateTime publishedAt;
  final bool isPinned;
  final String? authorName;

  const Notice({
    required this.id,
    required this.title,
    required this.content,
    required this.publishedAt,
    required this.isPinned,
    this.authorName,
  });

  factory Notice.fromJson(Map<String, dynamic> json) {
    return Notice(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      publishedAt: DateTime.parse(json['publishedAt'] as String),
      isPinned: json['isPinned'] as bool? ?? false,
      authorName: json['authorName'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'publishedAt': publishedAt.toIso8601String(),
        'isPinned': isPinned,
        'authorName': authorName,
      };

  Notice copyWith({
    String? id,
    String? title,
    String? content,
    DateTime? publishedAt,
    bool? isPinned,
    String? authorName,
  }) {
    return Notice(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      publishedAt: publishedAt ?? this.publishedAt,
      isPinned: isPinned ?? this.isPinned,
      authorName: authorName ?? this.authorName,
    );
  }
}
```

## 禁止事項

1. 禁 `freezed`、`freezed_annotation`、`json_serializable`、`json_annotation`、`build_runner` —— 本規範不使用任何 codegen。
2. 禁在 model 內呼叫 API、讀寫本地儲存，或引入 `package:flutter/material.dart`。
3. 禁在 model 內放格式化邏輯 —— 日期顯示格式、金額千分位屬於 UI 層。
4. 禁用可變集合欄位；`List` 欄位一律 `final`，需修改時透過 `copyWith` 換整份。
5. 禁在 `fromJson` 內吞掉解析錯誤 —— 讓它拋出，由資料層 catch 成 `Failure`。

## 更多情境

巢狀 model、List 欄位、enum 轉換、清空欄位語意、泛型包裝、後端型別不穩的防禦解析
—— 見 `references/edge-cases.md`。
