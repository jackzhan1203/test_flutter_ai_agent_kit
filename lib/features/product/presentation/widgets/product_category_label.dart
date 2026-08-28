/// 「全部」分類的顯示文字，也是未選任何分類時的 chip 文字。
const String kAllCategoryLabel = '全部';

/// 分類 slug 對應的繁體中文顯示名稱（後端只給英文名）。
const Map<String, String> _categoryLabels = {
  'beauty': '美妝',
  'fragrances': '香氛',
  'furniture': '家具',
  'groceries': '食品雜貨',
  'home-decoration': '居家裝飾',
  'kitchen-accessories': '廚房用品',
  'laptops': '筆記型電腦',
  'mens-shirts': '男士襯衫',
  'mens-shoes': '男鞋',
  'mens-watches': '男錶',
  'mobile-accessories': '手機配件',
  'motorcycle': '機車',
  'skin-care': '保養品',
  'smartphones': '智慧型手機',
  'sports-accessories': '運動配件',
  'sunglasses': '太陽眼鏡',
  'tablets': '平板電腦',
  'tops': '女性上衣',
  'vehicle': '汽車',
  'womens-bags': '女用包款',
  'womens-dresses': '女裝洋裝',
  'womens-jewellery': '女性飾品',
  'womens-shoes': '女鞋',
  'womens-watches': '女錶',
};

/// 把分類 slug 轉成顯示用的中文名稱。
///
/// 這是在地化決策而不是後端資料，所以放在 presentation 層，不放進 model。
/// 收 `String slug` 而非 `ProductCategory`，詳情頁才能直接用
/// （`Product.category` 存的就是 slug），不必為了顯示分類名去撈整份清單。
///
/// 對照表沒收錄的 slug（後端日後新增分類）依序退回 [fallbackName]
/// 與 slug 本身，不顯示空白。
String productCategoryLabel(String slug, {String? fallbackName}) {
  final label = _categoryLabels[slug];
  if (label != null) return label;

  final name = fallbackName;
  if (name != null && name.isNotEmpty) return name;

  return slug;
}
