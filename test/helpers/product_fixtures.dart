import 'package:test_flutter_ai_agent_kit/features/product/data/models/paged_products.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_dimensions.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_meta.dart';
import 'package:test_flutter_ai_agent_kit/features/product/data/models/product_review.dart';

/// 一筆完整的商品 JSON，欄位與 DummyJSON 的實際回應一致。
///
/// 預設值刻意**沒有 brand** —— 後端部分商品缺這個欄位，
/// 用它當預設可以確保每個吃這份假資料的測試都順帶驗到「缺欄位不崩潰」。
Map<String, dynamic> productJson({
  int id = 1,
  String title = '測試商品',
  double price = 9.99,
  double discountPercentage = 10.48,
  double rating = 2.56,
  int stock = 99,
  String availabilityStatus = 'In Stock',
  List<String> images = const ['https://example.com/1.webp'],
  String? brand,
}) {
  return {
    'id': id,
    'title': title,
    'description': '測試用的商品描述',
    'category': 'beauty',
    'price': price,
    'discountPercentage': discountPercentage,
    'rating': rating,
    'stock': stock,
    'tags': const ['beauty'],
    'weight': 4,
    'dimensions': const {'width': 15.14, 'height': 13.08, 'depth': 22.99},
    'warrantyInformation': '1 week warranty',
    'shippingInformation': 'Ships in 3-5 business days',
    'availabilityStatus': availabilityStatus,
    'returnPolicy': 'No return policy',
    'reviews': const [
      {
        'rating': 3,
        'comment': '不推薦',
        'date': '2025-04-30T09:41:02.053Z',
        'reviewerName': '王小明',
        'reviewerEmail': 'test@example.com',
      },
    ],
    'meta': const {
      'createdAt': '2025-04-30T09:41:02.053Z',
      'updatedAt': '2025-04-30T09:41:02.053Z',
      'barcode': '5784719087687',
    },
    'images': images,
    'thumbnail': 'https://example.com/thumbnail.webp',
    'brand': ?brand,
  };
}

/// 分類端點回的是**裸陣列**（沒有外層 key），與真實後端一致。
const List<Map<String, dynamic>> categoriesJson = [
  {
    'slug': 'beauty',
    'name': 'Beauty',
    'url': 'https://stub.local/products/category/beauty',
  },
  {
    'slug': 'tops',
    'name': 'Tops',
    'url': 'https://stub.local/products/category/tops',
  },
];

/// 直接建構 [Product]，不經過 `fromJson`。
///
/// 給資料層與 provider 的測試用 —— 那些測試要驗的是流程與狀態，
/// 不該因為 JSON 解析出問題而一起變紅，診斷時才分得清是哪一層壞了。
Product buildProduct({
  int id = 1,
  String title = '測試商品',
  double price = 9.99,
  double discountPercentage = 10.48,
  AvailabilityStatus availabilityStatus = AvailabilityStatus.inStock,
  String? brand,
}) {
  return Product(
    id: id,
    title: title,
    description: '測試用的商品描述',
    category: 'beauty',
    price: price,
    discountPercentage: discountPercentage,
    rating: 2.56,
    stock: 99,
    tags: const ['beauty'],
    weight: 4,
    dimensions: const ProductDimensions(
      width: 15.14,
      height: 13.08,
      depth: 22.99,
    ),
    warrantyInformation: '1 week warranty',
    shippingInformation: 'Ships in 3-5 business days',
    availabilityStatus: availabilityStatus,
    returnPolicy: 'No return policy',
    reviews: [
      ProductReview(
        rating: 3,
        comment: '不推薦',
        date: DateTime.utc(2025, 4, 30, 9, 41, 2, 53),
        reviewerName: '王小明',
        reviewerEmail: 'test@example.com',
      ),
    ],
    meta: ProductMeta(
      createdAt: DateTime.utc(2025, 4, 30, 9, 41, 2, 53),
      updatedAt: DateTime.utc(2025, 4, 30, 9, 41, 2, 53),
      barcode: '5784719087687',
    ),
    images: const ['https://example.com/1.webp'],
    thumbnail: 'https://example.com/thumbnail.webp',
    brand: brand,
  );
}

/// 產生 [count] 筆 id 連號的商品，用來驗分頁追加的順序與筆數。
///
/// [startId] 讓第二批的 id 接在第一批後面，追加後才看得出有沒有接錯位置。
List<Product> buildProducts(int count, {int startId = 1}) {
  return List.generate(
    count,
    (i) => buildProduct(id: startId + i, title: '商品 ${startId + i}'),
  );
}

/// 一批分頁商品。[total] 是後端回報的總筆數，決定 `hasMore`。
PagedProducts buildPaged({
  required List<Product> products,
  required int total,
  int skip = 0,
  int limit = 20,
}) {
  return PagedProducts(
    products: products,
    total: total,
    skip: skip,
    limit: limit,
  );
}
