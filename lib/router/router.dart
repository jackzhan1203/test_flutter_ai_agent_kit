import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/cart_page.dart';
import 'package:test_flutter_ai_agent_kit/features/cart/presentation/pages/order_confirm_page.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/pages/product_detail_page.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/pages/product_list_page.dart';

/// 全專案唯一的路徑來源。頁面內不得硬編路徑字串。
abstract final class AppRouter {
  static const String products = '/products';
  static const String productDetail = '$products/detail';

  static const String cart = '/cart';

  /// 訂單確認頁。比照 productDetail，path 寫全路徑並註冊為 top-level 路由。
  static const String orderConfirm = '$cart/confirm';

  /// 組出商品詳情的完整位置（含 id 查詢參數）。
  static String productDetailLocation(int id) => '$productDetail?id=$id';
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRouter.products,
    routes: [
      GoRoute(
        path: AppRouter.products,
        name: 'ProductList',
        builder: (_, _) => const ProductListPage(),
      ),
      GoRoute(
        path: AppRouter.productDetail,
        name: 'ProductDetail',
        builder: (_, state) => ProductDetailPage(
          // id 缺失或格式錯誤時給 0；後端查不到會回 404，畫面顯示「找不到資料」。
          productId: int.tryParse(state.uri.queryParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: AppRouter.cart,
        name: 'Cart',
        builder: (_, _) => const CartPage(),
      ),
      GoRoute(
        path: AppRouter.orderConfirm,
        name: 'OrderConfirm',
        builder: (_, _) => const OrderConfirmPage(),
      ),
    ],
  );
});
