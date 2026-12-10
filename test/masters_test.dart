// The admin console's Masters menu on the phone: the menu of lists a role may view and
// a read-only list with search, the Active / Inactive filter and where each row belongs.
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
import 'package:ptglobal_app/features/staff/console_modules.dart';
import 'package:ptglobal_app/features/staff/masters/master_list_screen.dart';
import 'package:ptglobal_app/features/staff/masters/masters_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    if (o.path == '/console/masters') {
      data = {
        'masters': [
          {'key': 'boards', 'label': 'Boards', 'group': 'School'},
          {'key': 'grades', 'label': 'Classes', 'group': 'School'},
          {'key': 'countries', 'label': 'Countries', 'group': 'Location'},
        ],
      };
    } else if (o.path == '/console/masters/grades') {
      final st = o.queryParameters['status'];
      data = {
        'label': 'Classes',
        'has_status': true,
        'rows': [
          if (st != '0')
            {
              'id': 1,
              'title': 'Class 5',
              'code': 'G5',
              'context': ['India', 'CBSE'],
              'status': 1,
              'approval': null,
            },
          if (st != '1')
            {
              'id': 2,
              'title': 'Class 6',
              'code': 'G6',
              'context': ['India'],
              'status': 0,
              'approval': null,
            },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    } else if (o.path == '/console/masters/cities') {
      data = {
        'label': 'Cities',
        'has_status': true,
        'rows': [
          {
            'id': 3,
            'title': 'Surat',
            'code': '395001',
            'context': ['Gujarat'],
            'status': 1,
            'approval': 0,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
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

  Future<void> show(WidgetTester t, Widget home, AuthUser user) async {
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
          home: home,
        ),
      ),
    );
    await _run(t);
  }

  Future<void> done(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await _run(t, 600);
  }

  const user = AuthUser(id: 1, name: 'Editor', permissions: {'grade.view'});

  test(
    'Masters shows for any one master view permission and for none else',
    () {
      expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
      expect(permittedModules(user).map((m) => m.id), ['Masters']);
      expect(
        permittedModules(
          const AuthUser(id: 2, name: 'P', permissions: {'fee_setup.view'}),
        ).map((m) => m.id),
        ['Masters'],
      );
      expect(
        permittedModules(
          const AuthUser(id: 3, name: 'P', permissions: {'grade.add'}),
        ),
        isEmpty,
      );
    },
  );

  testWidgets('the menu lists the masters the server allows, by group', (
    t,
  ) async {
    server = _Server();
    await show(t, const MastersScreen(), user);
    expect(find.text('School'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('College'), findsNothing);
    expect(find.text('Boards'), findsOneWidget);
    expect(find.text('Classes'), findsOneWidget);
    expect(find.text('Countries'), findsOneWidget);
    expect(
      find.textContaining('Add, change, delete and import are on the website'),
      findsOneWidget,
    );
    expect(find.byTooltip('Add'), findsNothing);
    await done(t);
  });

  testWidgets('opening a master shows its rows and where each belongs', (
    t,
  ) async {
    server = _Server();
    await show(t, const MastersScreen(), user);
    await t.tap(find.text('Classes'));
    await _run(t);
    expect(find.text('Class 5'), findsOneWidget);
    expect(find.text('CBSE'), findsOneWidget);
    expect(find.text('Class 6'), findsOneWidget);
    expect(find.text('Inactive'), findsWidgets);
    // View only: nothing to add, change or delete.
    expect(find.byIcon(Icons.add_rounded), findsNothing);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(find.byIcon(Icons.edit_rounded), findsNothing);
    await done(t);
  });

  testWidgets('the Active / Inactive filter and search go to the server', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const MasterListScreen(keyName: 'grades', label: 'Classes'),
      user,
    );
    await t.tap(find.widgetWithText(ChoiceChip, 'Active'));
    await _run(t);
    expect(find.text('Class 6'), findsNothing);
    expect(server.calls.any((c) => c.$3['status'] == '1'), isTrue);
    await t.enterText(find.byType(TextField), 'five');
    await _run(t, 800);
    expect(server.calls.any((c) => c.$3['search'] == 'five'), isTrue);
    await done(t);
  });

  testWidgets('a pending city shows its approval', (t) async {
    server = _Server();
    await show(
      t,
      const MasterListScreen(keyName: 'cities', label: 'Cities'),
      user,
    );
    expect(find.text('Surat'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Gujarat'), findsOneWidget);
    await done(t);
  });
}
