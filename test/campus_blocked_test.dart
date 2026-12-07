// A campus rejected or suspended after sign-in stops the staff login at once, as the website does.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';

class _Server implements HttpClientAdapter {
  _Server(this.status, this.code);
  final int status;
  final String code;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async => ResponseBody.fromString(
    jsonEncode({'success': false, 'message': 'Blocked.', 'code': code}),
    status,
    headers: {
      'content-type': ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

Future<int> _calls(int status, String code) async {
  var out = 0;
  final api = ApiClient(
    readToken: () => 't',
    onUnauthorized: () => out++,
    dio: Dio(
      BaseOptions(baseUrl: 'http://x/api/v1', validateStatus: (_) => true),
    )..httpClientAdapter = _Server(status, code),
  );
  await expectLater(api.get('/console/contests'), throwsA(isA<ApiException>()));
  return out;
}

void main() {
  test('403 campus_blocked signs the person out', () async {
    expect(await _calls(403, 'campus_blocked'), 1);
  });

  test('an ordinary 403 does not sign out', () async {
    expect(await _calls(403, 'forbidden'), 0);
  });
}
