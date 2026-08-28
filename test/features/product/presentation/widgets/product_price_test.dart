import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/features/product/presentation/widgets/product_price.dart';

void main() {
  group('formatTwdPrice', () {
    test('零與一般金額', () {
      expect(formatTwdPrice(0), 'NT\$0.00');
      expect(formatTwdPrice(8.943048), 'NT\$8.94');
      expect(formatTwdPrice(1299), 'NT\$1,299.00');
    });

    test('千分位每三位一個逗號', () {
      expect(formatTwdPrice(999), 'NT\$999.00');
      expect(formatTwdPrice(1000), 'NT\$1,000.00');
      expect(formatTwdPrice(1234567.5), 'NT\$1,234,567.50');
    });

    test('第三位小數四捨五入', () {
      expect(formatTwdPrice(999.994), 'NT\$999.99');
      expect(formatTwdPrice(999.995), 'NT\$1,000.00');
      // 進位跨過千位時，逗號必須依進位後的整數部分插入。
      expect(formatTwdPrice(999.999), 'NT\$1,000.00');
    });

    test('負數的負號在幣別符號前', () {
      expect(formatTwdPrice(-50), '-NT\$50.00');
      expect(formatTwdPrice(-1234.5), '-NT\$1,234.50');
      // 四捨五入後等於 0 時不留一個沒有意義的負號。
      expect(formatTwdPrice(-0.001), 'NT\$0.00');
    });

    test('NaN 與 Infinity 不拋例外，退回零元', () {
      expect(formatTwdPrice(double.nan), 'NT\$0.00');
      expect(formatTwdPrice(double.infinity), 'NT\$0.00');
      expect(formatTwdPrice(double.negativeInfinity), 'NT\$0.00');
    });
  });
}
