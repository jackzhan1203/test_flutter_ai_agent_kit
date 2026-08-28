import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_review.dart';

Map<String, dynamic> _reviewJson({
  Object rating = 3,
  String date = '2025-04-30T09:41:02.053Z',
}) {
  return {
    'rating': rating,
    'comment': '不推薦',
    'date': date,
    'reviewerName': '王小明',
    'reviewerEmail': 'test@example.com',
  };
}

void main() {
  group('ProductReview.fromJson', () {
    test('解析各欄位', () {
      final review = ProductReview.fromJson(_reviewJson());

      expect(review.rating, 3.0);
      expect(review.comment, '不推薦');
      expect(review.reviewerName, '王小明');
      expect(review.reviewerEmail, 'test@example.com');
    });

    test('整數評分轉成 double', () {
      // 後端評分多半是整數（3 而不是 3.0），直接 `as double` 會爆。
      expect(ProductReview.fromJson(_reviewJson(rating: 3)).rating, 3.0);
      expect(ProductReview.fromJson(_reviewJson(rating: 4.5)).rating, 4.5);
    });

    test('ISO 8601 日期解析成 DateTime', () {
      final review = ProductReview.fromJson(_reviewJson());

      expect(review.date, DateTime.parse('2025-04-30T09:41:02.053Z'));
      // 詳情頁顯示的是 yyyy/MM/dd，年月日必須正確落位。
      expect(review.date.toUtc().year, 2025);
      expect(review.date.toUtc().month, 4);
      expect(review.date.toUtc().day, 30);
    });

    test('日期格式不合法時拋出，由資料層轉成 Failure', () {
      expect(
        () => ProductReview.fromJson(_reviewJson(date: '2025/04/30')),
        throwsFormatException,
      );
    });

    test('必要欄位缺失時拋出', () {
      final json = _reviewJson()..remove('reviewerName');

      expect(() => ProductReview.fromJson(json), throwsA(isA<TypeError>()));
    });
  });

  group('ProductReview.toJson', () {
    test('與 fromJson 對稱', () {
      final original = ProductReview.fromJson(_reviewJson(rating: 4.5));

      final restored = ProductReview.fromJson(original.toJson());

      expect(restored.rating, original.rating);
      expect(restored.comment, original.comment);
      expect(restored.date, original.date);
      expect(restored.reviewerName, original.reviewerName);
      expect(restored.reviewerEmail, original.reviewerEmail);
    });
  });
}
