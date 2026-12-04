// "Resend code": waits the server's time, never double-sends, obeys a 429.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';
import 'package:ptglobal_app/core/resend_code.dart';
import 'package:ptglobal_app/core/theme.dart';

Widget _host(ResendCode child) => MaterialApp(
  theme: buildPtgTheme(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('counts down, then resends once, then waits again', (t) async {
    var sent = 0;
    await t.pumpWidget(
      _host(
        ResendCode(
          initialSeconds: 3,
          onResend: () async {
            sent++;
            return 60;
          },
        ),
      ),
    );
    expect(find.text('Resend code in 3s'), findsOneWidget);
    await t.tap(find.byType(TextButton)); // too early: nothing happens
    await t.pump();
    expect(sent, 0);

    await t.pump(const Duration(seconds: 3));
    expect(find.text("Didn't get it? Resend code"), findsOneWidget);
    await t.tap(find.byType(TextButton));
    await t.tap(find.byType(TextButton)); // double tap
    await t.pump();
    expect(sent, 1);
    expect(find.text('Resend code in 1:00'), findsOneWidget);
    expect(find.text('Code sent again. Check your inbox.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a "please wait" answer uses the server time, not ours', (
    t,
  ) async {
    await t.pumpWidget(
      _host(
        ResendCode(
          initialSeconds: 0,
          onResend: () async => throw ApiException(
            kind: ApiErrorKind.throttled,
            status: 429,
            errors: const {
              'login': [
                'Please wait 20 seconds before requesting another OTP.',
              ],
            },
            code: 'otp_resend_wait',
            message: 'Please wait 20 seconds before requesting another OTP.',
            data: const {'resend_seconds': 20},
          ),
        ),
      ),
    );
    await t.tap(find.byType(TextButton));
    await t.pump();
    expect(find.text('Resend code in 20s'), findsOneWidget);
    expect(find.textContaining('Please wait 20 seconds'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('offline says so and stays ready to retry', (t) async {
    await t.pumpWidget(
      _host(
        ResendCode(
          initialSeconds: 0,
          onResend: () async =>
              throw ApiException(kind: ApiErrorKind.network, message: 'x'),
        ),
      ),
    );
    await t.tap(find.byType(TextButton));
    await t.pump();
    expect(find.textContaining('No internet'), findsOneWidget);
    expect(find.text("Didn't get it? Resend code"), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
