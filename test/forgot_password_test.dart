// The email typed on the screen is the one sent to the server.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/auth/forgot_password_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final sent = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    sent.add(o.data);
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'message': 'ok', 'data': {}}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('a typed email is sent, not the empty first value', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final server = _Server();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          apiProvider.overrideWithValue(
            ApiClient(
              readToken: () => null,
              dio: Dio(
                BaseOptions(
                  baseUrl: 'http://x/api/v1',
                  validateStatus: (_) => true,
                ),
              )..httpClientAdapter = server,
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildPtgTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const ForgotPasswordScreen(),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '  student@example.test ');
    await tester.ensureVisible(find.text('SEND CODE'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('SEND CODE'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(server.sent.single, {'email': 'student@example.test'});
    expect(find.text('Enter the code'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
