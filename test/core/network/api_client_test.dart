import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_flutter_ai_agent_kit/core/exceptions/exceptions.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';

/// 建立一個永遠以 [error] 拒絕請求的 client，用來驗錯誤映射。
ApiClient _rejectingClient(DioException Function(RequestOptions o) error) {
  final client = ApiClient(baseUrl: 'https://stub.local');

  client.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.reject(error(options)),
    ),
  );

  return client;
}

/// 以指定的 [type] 拒絕請求；有 [status] 時附上帶該狀態碼的回應。
ApiClient _clientFailingWith(DioExceptionType type, {int? status}) {
  return _rejectingClient(
    (options) => DioException(
      requestOptions: options,
      type: type,
      response: status == null
          ? null
          : Response<dynamic>(requestOptions: options, statusCode: status),
    ),
  );
}

/// 以 HTTP 狀態碼拒絕請求（`badResponse`，最常見的失敗形式）。
ApiClient _clientReturningStatus(int status) =>
    _clientFailingWith(DioExceptionType.badResponse, status: status);

/// 比對 [AppException] 的三個欄位。
Matcher _appException({
  required String message,
  required AppErrorType type,
  String? code,
}) {
  return isA<AppException>()
      .having((e) => e.message, 'message', message)
      .having((e) => e.type, 'type', type)
      .having((e) => e.code, 'code', code);
}

/// `ApiClient` 是唯一的 dio 封裝，職責只有兩件：送出請求、
/// 把 `DioException` 映射成帶**繁體中文訊息**的 `AppException`。
///
/// 這層映射壞掉的後果是使用者看到英文技術訊息或空白錯誤，
/// 而 `flutter analyze` 完全抓不到，因此逐個分支釘死。
void main() {
  group('ApiClient 的成功路徑', () {
    test('回應原樣返回，不做任何解析或包裝', () async {
      final client = ApiClient(baseUrl: 'https://stub.local');
      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: const {'id': 1},
            ),
          ),
        ),
      );

      final response = await client.get('/products/1');

      expect(response.statusCode, 200);
      expect(response.data, const {'id': 1});
    });

    test('query 參數會送到 dio', () async {
      final client = ApiClient(baseUrl: 'https://stub.local');
      Map<String, dynamic>? sent;

      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent = options.queryParameters;
            handler.resolve(
              Response<dynamic>(requestOptions: options, statusCode: 200),
            );
          },
        ),
      );

      await client.get('/products', query: {'limit': 20, 'skip': 40});

      expect(sent, {'limit': 20, 'skip': 40});
    });
  });

  group('ApiClient 的錯誤映射', () {
    test('取消請求', () {
      expect(
        _clientFailingWith(DioExceptionType.cancel).get('/x'),
        throwsA(
          _appException(message: '請求已取消', type: AppErrorType.cancelled),
        ),
      );
    });

    test('三種逾時都映射成同一則逾時訊息', () {
      const timeouts = [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
      ];

      for (final type in timeouts) {
        expect(
          _clientFailingWith(type).get('/x'),
          throwsA(
            _appException(
              message: '連線逾時，請稍後再試',
              type: AppErrorType.timeout,
            ),
          ),
          reason: '$type 應映射為逾時',
        );
      }
    });

    test('連線失敗', () {
      expect(
        _clientFailingWith(DioExceptionType.connectionError).get('/x'),
        throwsA(
          _appException(
            message: '網路連線異常，請檢查網路狀態',
            type: AppErrorType.network,
          ),
        ),
      );
    });

    test('401 未授權', () {
      expect(
        _clientReturningStatus(401).get('/x'),
        throwsA(
          _appException(
            message: '登入已過期，請重新登入',
            type: AppErrorType.unauthorized,
            code: '401',
          ),
        ),
      );
    });

    test('403 沒有權限', () {
      expect(
        _clientReturningStatus(403).get('/x'),
        throwsA(
          _appException(
            message: '沒有權限執行此操作',
            type: AppErrorType.forbidden,
            code: '403',
          ),
        ),
      );
    });

    test('404 找不到資料', () {
      expect(
        _clientReturningStatus(404).get('/x'),
        throwsA(
          _appException(
            message: '找不到資料',
            type: AppErrorType.notFound,
            code: '404',
          ),
        ),
      );
    });

    test('5xx 一律是伺服器錯誤，code 帶回實際狀態碼', () {
      expect(
        _clientReturningStatus(500).get('/x'),
        throwsA(
          _appException(
            message: '伺服器發生錯誤，請稍後再試',
            type: AppErrorType.server,
            code: '500',
          ),
        ),
      );
      expect(
        _clientReturningStatus(503).get('/x'),
        throwsA(
          _appException(
            message: '伺服器發生錯誤，請稍後再試',
            type: AppErrorType.server,
            code: '503',
          ),
        ),
      );
    });

    test('其他狀態碼落到兜底訊息', () {
      expect(
        _clientReturningStatus(400).get('/x'),
        throwsA(
          _appException(
            message: '連線失敗，請稍後再試',
            type: AppErrorType.unknown,
            code: '400',
          ),
        ),
      );
    });

    test('連狀態碼都沒有時，兜底訊息的 code 為 null', () {
      expect(
        _clientFailingWith(DioExceptionType.unknown).get('/x'),
        throwsA(
          _appException(
            message: '連線失敗，請稍後再試',
            type: AppErrorType.unknown,
          ),
        ),
      );
    });

    test('取消與逾時的判斷優先於狀態碼', () {
      // 取消時 dio 可能仍帶著上一輪的回應，此時要回報「已取消」而不是 5xx，
      // 否則使用者自己按返回也會看到一則伺服器錯誤。
      expect(
        _clientFailingWith(DioExceptionType.cancel, status: 500).get('/x'),
        throwsA(
          _appException(message: '請求已取消', type: AppErrorType.cancelled),
        ),
      );
      expect(
        _clientFailingWith(DioExceptionType.receiveTimeout, status: 500)
            .get('/x'),
        throwsA(
          _appException(
            message: '連線逾時，請稍後再試',
            type: AppErrorType.timeout,
          ),
        ),
      );
    });

    test('post／put／delete 走的是同一套映射', () {
      final client = _clientReturningStatus(404);
      final matcher = throwsA(
        _appException(
          message: '找不到資料',
          type: AppErrorType.notFound,
          code: '404',
        ),
      );

      expect(client.post('/x'), matcher);
      expect(client.put('/x'), matcher);
      expect(client.delete('/x'), matcher);
    });

    test('對外拋的一定是 AppException，不會漏出 DioException', () {
      // 上層只認 AppException；漏一個 DioException 出去，
      // 資料層的 `on AppException` 就接不到，例外會一路炸到 UI。
      expect(
        _clientReturningStatus(404).get('/x'),
        throwsA(isNot(isA<DioException>())),
      );
    });
  });
}
