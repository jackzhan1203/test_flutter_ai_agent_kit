import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/result/result.dart';

/// `Result<T>` 是專案硬規則第 4 條的載體：資料層一律回傳它，不把例外丟給上層。
///
/// [Result.fold] 是上層取值的唯一入口，走錯分支就等於把失敗當成功處理，
/// 因此這裡逐條驗證兩個分支各自被呼叫、且參數完整帶到。
void main() {
  group('Result.fold', () {
    test('成功時只走 onSuccess，並帶入資料', () {
      const result = Success<int>(42);
      var failureCalled = false;

      final value = result.fold(
        onSuccess: (data) => data,
        onFailure: (message, code) {
          failureCalled = true;
          return -1;
        },
      );

      expect(value, 42);
      expect(failureCalled, isFalse);
    });

    test('失敗時只走 onFailure，並帶入訊息與代碼', () {
      const result = Failure<int>(message: '找不到資料', code: '404');
      var successCalled = false;
      String? capturedMessage;
      String? capturedCode;

      result.fold(
        onSuccess: (data) {
          successCalled = true;
        },
        onFailure: (message, code) {
          capturedMessage = message;
          capturedCode = code;
        },
      );

      expect(successCalled, isFalse);
      expect(capturedMessage, '找不到資料');
      expect(capturedCode, '404');
    });

    test('沒有代碼的失敗，code 為 null', () {
      const result = Failure<int>(message: '取得商品列表失敗');

      final code = result.fold(
        onSuccess: (_) => '不該走到這裡',
        onFailure: (message, code) => code,
      );

      expect(code, isNull);
    });

    test('可以摺成與 T 無關的型別', () {
      // provider 就是靠這個把 Result 轉成 AsyncValue 或直接拋出例外。
      const result = Success<List<int>>([1, 2, 3]);

      final text = result.fold(
        onSuccess: (data) => '共 ${data.length} 筆',
        onFailure: (message, code) => message,
      );

      expect(text, '共 3 筆');
    });
  });

  group('Result 的便利存取', () {
    test('isSuccess 分辨兩種分支', () {
      expect(const Success<int>(1).isSuccess, isTrue);
      expect(const Failure<int>(message: '失敗').isSuccess, isFalse);
    });

    test('dataOrNull 在失敗時給 null 而不是拋例外', () {
      expect(const Success<int>(1).dataOrNull, 1);
      expect(const Failure<int>(message: '失敗').dataOrNull, isNull);
    });

    test('成功但資料本身是 null 時，dataOrNull 仍是 null', () {
      // 可空型別的成功與失敗無法只靠 dataOrNull 分辨，
      // 這正是需要 fold 的原因 —— 這條斷言把該限制釘住。
      const result = Success<int?>(null);

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull, isNull);
    });
  });
}
