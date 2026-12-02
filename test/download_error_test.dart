import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';

class _Reply implements HttpClientAdapter {
  _Reply(this.status, this.body);
  final int status;
  final String body;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async => ResponseBody.fromString(body, status);
  @override
  void close({bool force = false}) {}
}

ApiClient _api(int status, String body) => ApiClient(
  readToken: () => 't',
  dio: Dio(BaseOptions(baseUrl: 'http://x/api', validateStatus: (_) => true))
    ..httpClientAdapter = _Reply(status, body),
);

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('dl'));
  tearDown(() => dir.deleteSync(recursive: true));

  test(
    'a failed download shows the server reason and leaves no file',
    () async {
      final path = '${dir.path}/b.pdf';
      await expectLater(
        _api(
          404,
          '{"success":false,"message":"Brochure file missing."}',
        ).download('/b', path),
        throwsA(
          isA<ApiException>().having(
            (e) => e.friendly,
            'message',
            'Brochure file missing.',
          ),
        ),
      );
      expect(File(path).existsSync(), false);
    },
  );

  test('framework errors are not shown to students', () async {
    await expectLater(
      _api(
        404,
        '{"message":"No query results for model [App\\Models\\X] null"}',
      ).download('/b', '${dir.path}/c.pdf'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.friendly,
          'message',
          'This file is not available yet.',
        ),
      ),
    );
  });

  test('a good download is kept', () async {
    final path = '${dir.path}/ok.pdf';
    await _api(200, '%PDF-1.4 hello').download('/ok', path);
    expect(File(path).readAsStringSync(), startsWith('%PDF'));
  });
}
