import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_meta.dart';

Map<String, dynamic> _metaJson({
  String createdAt = '2025-04-30T09:41:02.053Z',
  String updatedAt = '2025-05-01T10:00:00.000Z',
}) {
  return {
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'barcode': '5784719087687',
  };
}

void main() {
  group('ProductMeta.fromJson', () {
    test('兩個時間各自解析，不會互相取代', () {
      final meta = ProductMeta.fromJson(_metaJson());

      expect(meta.createdAt, DateTime.parse('2025-04-30T09:41:02.053Z'));
      expect(meta.updatedAt, DateTime.parse('2025-05-01T10:00:00.000Z'));
      expect(meta.barcode, '5784719087687');
    });

    test('日期格式不合法時拋出，由資料層轉成 Failure', () {
      expect(
        () => ProductMeta.fromJson(_metaJson(createdAt: 'not-a-date')),
        throwsFormatException,
      );
    });

    test('必要欄位缺失時拋出', () {
      final json = _metaJson()..remove('barcode');

      expect(() => ProductMeta.fromJson(json), throwsA(isA<TypeError>()));
    });
  });

  group('ProductMeta.toJson', () {
    test('與 fromJson 對稱', () {
      final original = ProductMeta.fromJson(_metaJson());

      final restored = ProductMeta.fromJson(original.toJson());

      expect(restored.createdAt, original.createdAt);
      expect(restored.updatedAt, original.updatedAt);
      expect(restored.barcode, original.barcode);
    });
  });
}
