// A juror's phone: the Jury tab, their own contests, and only their own entries.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/app_config.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/session/auth_models.dart';
import 'package:ptglobal_app/features/staff/staff_shell.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, Map<String, dynamic>)>[];
  bool empty = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.path, o.queryParameters));
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    switch (o.path) {
      case '/console/jury/desk':
        data = {
          'contests': empty
              ? []
              : [
                  {
                    'id': 5,
                    'name': 'Colours of India Painting',
                    'type': 'painting',
                    'mode': 'online',
                    'allows_score': true,
                    'results_published': false,
                    'assigned': 3,
                    'scored': 1,
                    'pending': 2,
                  },
                ],
          'totals': {'assigned': empty ? 0 : 3, 'scored': empty ? 0 : 1},
        };
      case '/console/contests/5/jury/entries':
        data = {
          'entries': [
            {
              'id': 31,
              'entry': 'BTX3ANY',
              'jurors': [
                {'user_id': 2, 'name': 'Other Juror', 'score': 6.8},
              ],
              'scored': 1,
              'need': 2,
              'status': 'in_progress',
              'status_label': 'Needs score',
              'mine': true,
              'my_score': null,
              'can_score': true,
            },
            {
              'id': 26,
              'entry': 'ZZ99XYZ',
              'jurors': [],
              'scored': 1,
              'need': 2,
              'status': 'in_progress',
              'status_label': 'Needs score',
              'mine': true,
              'my_score': 7.5,
              'can_score': true,
            },
          ],
          'pool': [],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'ok',
        'data': data,
        'meta': meta,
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

Future<void> _run(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms; i += 100) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _Server server;

  Future<void> show(WidgetTester t, AuthUser user) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 900);
    addTearDown(t.view.reset);
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        appVersionProvider.overrideWith((_) async => '1.0.0'),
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
    await container
        .read(sessionProvider.notifier)
        .signIn(AuthResult('t', user));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAdminTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const StaffShell(),
        ),
      ),
    );
    await _run(t);
  }

  Future<void> done(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await _run(t, 600);
  }

  const juror = AuthUser(
    id: 9,
    name: 'Meera Kulkarni',
    role: 'Jury',
    permissions: {
      'dashboard.view',
      'contest.view',
      'contest.score',
      'contest.jury_view',
    },
  );

  test('only someone who may score and view the jury is a juror', () {
    expect(juror.isJuror, isTrue);
    expect(
      const AuthUser(id: 1, name: 'A', permissions: {'contest.score'}).isJuror,
      isFalse,
    );
    expect(const AuthUser(id: 2, name: 'B').isJuror, isFalse);
  });

  testWidgets('a juror gets a Jury tab with their contests and progress', (
    t,
  ) async {
    server = _Server();
    await show(t, juror);
    await t.tap(find.text('Jury'));
    await _run(t);
    expect(find.text('Jury desk'), findsOneWidget);
    expect(find.text('Colours of India Painting'), findsOneWidget);
    expect(find.text('2 to score'), findsOneWidget);
    expect(find.textContaining('1 of 3 scored'), findsOneWidget);
    await done(t);
  });

  testWidgets('a contest opens only the juror\'s own entries, no other marks', (
    t,
  ) async {
    server = _Server();
    await show(t, juror);
    await t.tap(find.text('Jury'));
    await _run(t);
    await t.tap(find.text('Colours of India Painting'));
    await _run(t);
    expect(find.text('My entries'), findsOneWidget);
    expect(find.text('BTX3ANY'), findsOneWidget);
    expect(find.text('Not scored yet'), findsOneWidget);
    expect(find.text('You scored 7.5'), findsOneWidget);
    expect(find.textContaining('Other Juror'), findsNothing);
    expect(find.text('Mine'), findsNothing);
    expect(
      server.calls.any((c) => c.$1.endsWith('/entries') && c.$2['mine'] == 1),
      isTrue,
    );
    await done(t);
  });

  testWidgets('a juror with nothing given yet sees a plain message', (t) async {
    server = _Server()..empty = true;
    await show(t, juror);
    await t.tap(find.text('Jury'));
    await _run(t);
    expect(
      find.textContaining('No contest has been given to you'),
      findsOneWidget,
    );
    await done(t);
  });

  testWidgets('someone who is not a juror has no Jury tab', (t) async {
    server = _Server();
    await show(
      t,
      const AuthUser(
        id: 3,
        name: 'P',
        permissions: {'dashboard.view', 'student.view'},
      ),
    );
    expect(find.text('Jury'), findsNothing);
    await done(t);
  });
}
