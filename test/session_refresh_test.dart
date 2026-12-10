// A role changed on the website shows in the app when it comes back to the
// front: the session asks the server again (the website checks every page).
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/session/auth_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  int meCalls = 0;
  bool forbidden = false;
  bool inactive = false;
  List<String> permissions = ['staff.view'];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    if (o.path == '/auth/me') meCalls++;
    if (inactive && o.path == '/console/staff') {
      return ResponseBody.fromString(
        jsonEncode({
          'success': false,
          'message': 'Your account is inactive. Contact support.',
          'code': 'inactive',
        }),
        401,
        headers: {
          'content-type': ['application/json'],
        },
      );
    }
    if (forbidden && o.path == '/console/staff') {
      return ResponseBody.fromString(
        jsonEncode({'success': false, 'message': 'You do not have access.'}),
        403,
        headers: {
          'content-type': ['application/json'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'ok',
        'data': {
          'user': {
            'id': 5,
            'name': 'Prakash',
            'role': 'Principal',
            'permissions': permissions,
          },
        },
        'meta': <String, dynamic>{},
      }),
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
  test('coming back after a while re-reads the permissions', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues({});
    final server = _Server();
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        apiProvider.overrideWithValue(
          ApiClient(
            readToken: () => 't',
            dio: Dio(
              BaseOptions(
                baseUrl: 'http://x/api/v1',
                validateStatus: (_) => true,
              ),
            )..httpClientAdapter = server,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.signIn(
      const AuthResult(
        't',
        AuthUser(
          id: 5,
          name: 'Prakash',
          permissions: {'staff.view', 'campus_role.view'},
        ),
      ),
    );

    // Just opened: nothing to ask.
    await session.refreshIfStale();
    expect(server.meCalls, 0);

    // Away long enough: asked, and the role lost a permission meanwhile.
    await session.refreshIfStale(Duration.zero);
    expect(server.meCalls, 1);
    final user = container.read(sessionProvider).user!;
    expect(user.can('staff.view'), isTrue);
    expect(user.can('campus_role.view'), isFalse);
  });

  test(
    'a refused call (403) makes the session read the permissions again',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      FlutterSecureStorage.setMockInitialValues({});
      final server = _Server()
        ..forbidden = true
        ..permissions = ['dashboard.view'];
      late final ProviderContainer container;
      container = ProviderContainer(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          apiProvider.overrideWith(
            (ref) => ApiClient(
              readToken: () => 't',
              onForbidden: () => unawaited(
                ref
                    .read(sessionProvider.notifier)
                    .refreshIfStale(Duration.zero),
              ),
              dio: Dio(
                BaseOptions(
                  baseUrl: 'http://x/api/v1',
                  validateStatus: (_) => true,
                ),
              )..httpClientAdapter = server,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(sessionProvider.notifier)
          .signIn(
            const AuthResult(
              't',
              AuthUser(id: 5, name: 'Prakash', permissions: {'staff.view'}),
            ),
          );
      await expectLater(
        container.read(apiProvider).get('/console/staff'),
        throwsA(isA<ApiException>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(server.meCalls, 1);
      expect(
        container.read(sessionProvider).user!.can('staff.view'),
        isFalse,
        reason: 'the menu now follows the new permissions',
      );
    },
  );

  test('an account switched off signs the person out and says why', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues({});
    final server = _Server()..inactive = true;
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        apiProvider.overrideWith(
          (ref) => ApiClient(
            readToken: () => 't',
            onUnauthorized: () => ref.read(sessionProvider.notifier).expire(),
            onInactive: (m) => ref.read(sessionProvider.notifier).noteExpiry(m),
            dio: Dio(
              BaseOptions(
                baseUrl: 'http://x/api/v1',
                validateStatus: (_) => true,
              ),
            )..httpClientAdapter = server,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .signIn(
          const AuthResult(
            't',
            AuthUser(id: 5, name: 'Prakash', permissions: {'staff.view'}),
          ),
        );
    // Signed in as staff: this phone now opens on the sign-in page.
    expect(prefs.getBool(SessionNotifier.staffDeviceKey), isTrue);
    await expectLater(
      container.read(apiProvider).get('/console/staff'),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s = container.read(sessionProvider);
    expect(s.signedIn, isFalse);
    expect(s.expired, isTrue);
    expect(s.expiredReason, 'Your account is inactive. Contact support.');
  });
}
