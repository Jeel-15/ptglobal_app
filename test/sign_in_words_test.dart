// The sign-in page does not talk about contests to a phone that last signed in
// school or college staff.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/app_config.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/features/auth/sign_in_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _show(WidgetTester t, {required bool staff}) async {
  SharedPreferences.setMockInitialValues({
    if (staff) SessionNotifier.staffDeviceKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(400, 900);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        appConfigProvider.overrideWith((_) async => <String, dynamic>{}),
      ],
      child: const MaterialApp(home: SignInScreen()),
    ),
  );
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('staff phone: campus words', (t) async {
    await _show(t, staff: true);
    expect(find.text('Sign in to your campus console.'), findsOneWidget);
    expect(find.textContaining('contests, ranks'), findsNothing);
  });

  testWidgets('any other phone: the student words', (t) async {
    await _show(t, staff: false);
    expect(find.textContaining('contests, ranks'), findsOneWidget);
  });
}
