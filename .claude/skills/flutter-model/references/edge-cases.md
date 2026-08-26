# Model 邊界情境

`SKILL.md` 的規則涵蓋一般欄位。以下是實務上會踩到的六種情況。

---

## 1. 巢狀 model

巢狀物件在 `fromJson` 內轉交給子 model 的 `fromJson`；`toJson` 則呼叫子物件的 `toJson()`。
**可為 null 的巢狀欄位必須先判 null**，不能直接轉型。

```dart
factory Notice.fromJson(Map<String, dynamic> json) {
  final authorJson = json['author'] as Map<String, dynamic>?;
  return Notice(
    id: json['id'] as String,
    author: authorJson == null ? null : Author.fromJson(authorJson),
  );
}

Map<String, dynamic> toJson() => {
      'id': id,
      'author': author?.toJson(),
    };
```

---

## 2. List 欄位

`null` 與空陣列都要吃得下來，統一補成空陣列，避免上層每次都要判 null。

```dart
tags: (json['tags'] as List? ?? [])
    .map((e) => e as String)
    .toList(),

attachments: (json['attachments'] as List? ?? [])
    .map((e) => Attachment.fromJson(e as Map<String, dynamic>))
    .toList(),
```

`copyWith` 換 List 時是**整份替換**，不做合併：

```dart
Notice copyWith({List<String>? tags}) =>
    Notice(tags: tags ?? this.tags);
```

---

## 3. enum 轉換

後端字串與 enum 的映射**明寫 switch**，不要用 `values.byName()` —— 後端傳來未知值時
`byName` 會拋出，而未知值是正常會發生的事（後端加了新狀態、App 還沒更新）。
一律落到 `unknown`。

```dart
enum NoticeCategory { system, activity, maintenance, unknown }

NoticeCategory _categoryFrom(String? raw) => switch (raw) {
      'SYSTEM' => NoticeCategory.system,
      'ACTIVITY' => NoticeCategory.activity,
      'MAINTENANCE' => NoticeCategory.maintenance,
      _ => NoticeCategory.unknown,
    };

String _categoryTo(NoticeCategory c) => switch (c) {
      NoticeCategory.system => 'SYSTEM',
      NoticeCategory.activity => 'ACTIVITY',
      NoticeCategory.maintenance => 'MAINTENANCE',
      NoticeCategory.unknown => '',
    };
```

---

## 4. 清空欄位語意

`copyWith` 的 `?? this.x` 寫法無法表達「把這個欄位設回 null」——
傳 `null` 會被當成「不修改」。需要清空語意時，額外加一個 `clearXxx` 旗標。

```dart
Notice copyWith({
  String? authorName,
  bool clearAuthorName = false,
}) {
  return Notice(
    authorName: clearAuthorName ? null : (authorName ?? this.authorName),
  );
}
```

用法：`notice.copyWith(clearAuthorName: true)`。
只在該欄位真的需要被清空時才加這個參數，不要每個 nullable 欄位都加。

---

## 5. 泛型包裝

分頁回應這類外殼固定、內容物不同的結構，用泛型 model，
並讓 `fromJson` 接收一個「怎麼解析單筆」的函式。

```dart
class PagedList<T> {
  final List<T> items;
  final int page;
  final int totalPages;

  const PagedList({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  factory PagedList.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) itemFromJson,
  ) {
    return PagedList(
      items: (json['items'] as List? ?? [])
          .map((e) => itemFromJson(e as Map<String, dynamic>))
          .toList(),
      page: json['page'] as int,
      totalPages: json['totalPages'] as int,
    );
  }
}
```

呼叫端：`PagedList.fromJson(json, Notice.fromJson)`。

---

## 6. 後端型別不穩的防禦解析

同一個欄位有時傳 `int`、有時傳 `"123"`，或數字欄位偶爾傳 `null` ——
這是後端常見狀況。寫私有 helper 統一處理，**不要**在每個欄位重複寫三元運算。

```dart
int _asInt(dynamic v, {int fallback = 0}) =>
    v is int ? v : int.tryParse('$v') ?? fallback;

double _asDouble(dynamic v, {double fallback = 0}) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? fallback;

bool _asBool(dynamic v) => v is bool ? v : v == 1 || v == '1' || v == 'true';
```

用法：`viewCount: _asInt(json['viewCount'])`。

> **判斷原則：** 只有在**確認後端真的會傳不一致的型別**時才用防禦解析。
> 規格明確的欄位一律照 `SKILL.md` 規則 6 直接顯式轉型 ——
> 過度防禦會把後端的 bug 藏起來，讓錯誤在更遠的地方才爆出來。
