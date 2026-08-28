import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';

import '../../../../helpers/product_fixtures.dart';

void main() {
  group('Product.fromJson', () {
    test('解析完整欄位', () {
      final product = Product.fromJson(productJson(brand: 'Essence'));

      expect(product.id, 1);
      expect(product.title, '測試商品');
      expect(product.description, '測試用的商品描述');
      expect(product.category, 'beauty');
      expect(product.price, 9.99);
      expect(product.discountPercentage, 10.48);
      expect(product.rating, 2.56);
      expect(product.stock, 99);
      expect(product.tags, ['beauty']);
      expect(product.weight, 4);
      expect(product.warrantyInformation, '1 week warranty');
      expect(product.shippingInformation, 'Ships in 3-5 business days');
      expect(product.returnPolicy, 'No return policy');
      expect(product.thumbnail, 'https://example.com/thumbnail.webp');
      expect(product.brand, 'Essence');
    });

    test('巢狀物件一併解析', () {
      final product = Product.fromJson(productJson());

      expect(product.dimensions.width, 15.14);
      expect(product.dimensions.height, 13.08);
      expect(product.dimensions.depth, 22.99);
      expect(product.meta.barcode, '5784719087687');
      expect(product.reviews, hasLength(1));
      expect(product.reviews.single.reviewerName, '王小明');
    });

    test('沒有 brand 欄位時為 null，不是空字串', () {
      // 後端部分商品缺這個欄位；UI 靠 null 判斷要不要顯示「品牌：未提供」。
      final product = Product.fromJson(productJson());

      expect(product.brand, isNull);
    });

    test('JSON 數字是整數時仍轉成 double', () {
      // 後端對整數金額會送 9 而不是 9.0，直接 `as double` 會在執行期爆掉。
      final json = productJson()
        ..['price'] = 9
        ..['discountPercentage'] = 0
        ..['rating'] = 3;

      final product = Product.fromJson(json);

      expect(product.price, 9.0);
      expect(product.discountPercentage, 0.0);
      expect(product.rating, 3.0);
    });

    test('清單欄位缺失時退回空清單，不是 null', () {
      final json = productJson()
        ..remove('tags')
        ..remove('reviews')
        ..remove('images');

      final product = Product.fromJson(json);

      expect(product.tags, isEmpty);
      expect(product.reviews, isEmpty);
      expect(product.images, isEmpty);
    });

    test('必要欄位缺失時拋出，由資料層轉成 Failure', () {
      final json = productJson()..remove('title');

      expect(() => Product.fromJson(json), throwsA(isA<TypeError>()));
    });
  });

  group('Product 的庫存狀態', () {
    AvailabilityStatus statusOf(String? raw) {
      final json = productJson();
      if (raw == null) {
        json.remove('availabilityStatus');
      } else {
        json['availabilityStatus'] = raw;
      }
      return Product.fromJson(json).availabilityStatus;
    }

    test('三種已知狀態各自對應', () {
      expect(statusOf('In Stock'), AvailabilityStatus.inStock);
      expect(statusOf('Low Stock'), AvailabilityStatus.lowStock);
      expect(statusOf('Out of Stock'), AvailabilityStatus.outOfStock);
    });

    test('後端新增狀態時落到 unknown 而不是解析失敗', () {
      // 整批商品因為一個沒見過的狀態字串就載不出來，是最不划算的失敗。
      expect(statusOf('Discontinued'), AvailabilityStatus.unknown);
      expect(statusOf(''), AvailabilityStatus.unknown);
    });

    test('欄位缺失時也是 unknown', () {
      expect(statusOf(null), AvailabilityStatus.unknown);
    });
  });

  group('Product 的折扣換算', () {
    test('有折扣時 hasDiscount 為真，價格照百分比折算', () {
      final product = Product.fromJson(productJson());

      expect(product.hasDiscount, isTrue);
      expect(product.discountedPrice, closeTo(8.943048, 0.000001));
    });

    test('沒有折扣時 discountedPrice 等於原價', () {
      final product = Product.fromJson(productJson(discountPercentage: 0));

      expect(product.hasDiscount, isFalse);
      expect(product.discountedPrice, product.price);
    });

    test('折扣未滿 1% 仍算有折扣', () {
      // UI 的「-0%」角標另有門檻，但換算本身不該把小折扣當成沒折扣。
      final product = Product.fromJson(productJson(discountPercentage: 0.4));

      expect(product.hasDiscount, isTrue);
      expect(product.discountedPrice, lessThan(product.price));
    });

    test('全額折扣時為零元', () {
      final product = Product.fromJson(productJson(discountPercentage: 100));

      expect(product.discountedPrice, 0);
    });
  });

  group('Product.toJson', () {
    test('與 fromJson 對稱，往返後欄位不變', () {
      final original = Product.fromJson(productJson(brand: 'Essence'));

      final restored = Product.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.price, original.price);
      expect(restored.discountPercentage, original.discountPercentage);
      expect(restored.stock, original.stock);
      expect(restored.brand, original.brand);
      expect(restored.availabilityStatus, original.availabilityStatus);
      expect(restored.dimensions.width, original.dimensions.width);
      expect(restored.meta.barcode, original.meta.barcode);
      expect(restored.reviews.single.comment, original.reviews.single.comment);
      expect(restored.images, original.images);
    });

    test('unknown 狀態序列化成空字串，往返後仍是 unknown', () {
      final json = productJson()..['availabilityStatus'] = 'Discontinued';
      final product = Product.fromJson(json);

      expect(product.toJson()['availabilityStatus'], '');
      expect(
        Product.fromJson(product.toJson()).availabilityStatus,
        AvailabilityStatus.unknown,
      );
    });
  });
}
