import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/shared/models/money.dart';

void main() {
  group('roundToCents', () {
    test('一般金額保留兩位小數', () {
      expect(roundToCents(8.9427), 8.94);
      expect(roundToCents(26.82), 26.82);
      expect(roundToCents(0), 0);
    });

    test('第三位小數四捨五入', () {
      expect(roundToCents(8.945), 8.95);
      expect(roundToCents(8.944), 8.94);
    });

    test('浮點乘法的尾差被吃掉', () {
      // 8.94 * 3 在 IEEE754 下可能落在 26.819999999999997。
      expect(roundToCents(8.94 * 3), 26.82);
    });

    test('負數同樣四捨五入', () {
      expect(roundToCents(-8.945), -8.95);
    });

    test('NaN 與 Infinity 退回 0，不拋例外', () {
      expect(roundToCents(double.nan), 0);
      expect(roundToCents(double.infinity), 0);
      expect(roundToCents(double.negativeInfinity), 0);
    });
  });
}
