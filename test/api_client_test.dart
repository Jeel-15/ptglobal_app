import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';

void main() {
  // Regression: a failing shared GET must not leak an unhandled async error.
  test('failed GET surfaces ApiException only to the caller', () async {
    final api = ApiClient(readToken: () => null);
    await expectLater(
      api.get('/dashboard'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          anyOf(ApiErrorKind.unauthenticated, ApiErrorKind.network),
        ),
      ),
    );
  });
}
