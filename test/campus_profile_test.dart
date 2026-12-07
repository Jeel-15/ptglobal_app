// The admin console's Campus profile page on the phone: the campus's details, the buttons that
// follow the permission, and a save that sends what was typed.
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
import 'package:ptglobal_app/features/staff/campus_profile/campus_profile_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canEdit = false;
  bool noCampus = false;
  Object? lastBody;
  Map<String, dynamic>? errors;

  Map<String, dynamic> profile() => {
    'kind': 'school',
    'name': 'Demo School',
    'code': 'SCH-001',
    'address': '12 Main Road',
    'pincode': '380001',
    'email': 'office@demo.test',
    'phone': '9000000000',
    'website': null,
    'city_name': 'Ahmedabad',
    'state': 'Gujarat',
    'city': 'Ahmedabad',
    'udise_code': 'U1',
    'affiliation_no': 'A-7',
    'boards': ['CBSE'],
    'brands': [
      {'field': 'logo', 'label': 'Logo', 'url': null},
      {'field': 'signature', 'label': 'Signature', 'url': null},
      {'field': 'stamp', 'label': 'Stamp', 'url': null},
    ],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    var status = 200;
    var message = 'ok';
    Object data = <String, dynamic>{};
    switch (o.path) {
      case '/console/campus-profile' when o.method == 'POST':
        lastBody = o.data;
        if (errors != null) {
          status = 422;
        } else {
          message = 'Campus profile saved.';
          data = {'profile': profile()};
        }
      case '/console/campus-profile':
        data = {
          'options': noCampus
              ? <Object>[]
              : [
                  {
                    'key': 'school-1',
                    'kind': 'school',
                    'id': 1,
                    'label': 'Demo School (School)',
                  },
                ],
          'selected': noCampus ? '' : 'school-1',
          'can': {'edit': canEdit},
          'profile': noCampus ? null : profile(),
        };
      case '/dashboard':
        data = {};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status < 400,
        'message': message,
        'data': data,
        'errors': ?errors,
        'meta': <String, dynamic>{},
      }),
      status,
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

  const user = AuthUser(
    id: 5,
    name: 'Prakash',
    permissions: {'campus_profile.view'},
  );

  test('Campus profile shows only for a role with campus_profile.view', () {
    expect(modulesFor(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(modulesFor(user).map((m) => m.id), ['Campus profile']);
  });

  testWidgets('view only: details are shown, nothing can be saved', (t) async {
    server = _Server();
    await show(t, const CampusProfileScreen(), user);
    expect(find.text('SCH-001'), findsOneWidget);
    expect(find.text('Gujarat'), findsOneWidget);
    expect(
      find.text('Your role can see this page but not change it.'),
      findsOneWidget,
    );
    expect(find.text('Save campus profile'), findsNothing);
    expect(find.text('Add'), findsNothing);
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets(
    'with campus_profile.edit a change enables Save and sends every field',
    (t) async {
      server = _Server()..canEdit = true;
      await show(t, const CampusProfileScreen(), user);
      expect(find.text('Save campus profile'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, 'Renamed School');
      await _run(t, 300);
      await t.tap(find.text('Save campus profile'));
      await _run(t);
      final form = server.lastBody as FormData;
      final fields = {for (final f in form.fields) f.key: f.value};
      expect(fields['campus'], 'school-1');
      expect(fields['name'], 'Renamed School');
      expect(fields['udise_code'], 'U1');
      expect(fields['address'], '12 Main Road');
      expect(form.files, isEmpty);
      await done(t);
    },
  );

  testWidgets('after saving, going back does not ask to discard', (t) async {
    server = _Server()..canEdit = true;
    await show(t, const CampusProfileScreen(), user);
    await t.enterText(find.byType(TextField).first, 'Renamed School');
    await _run(t, 300);
    await t.tap(find.text('Save campus profile'));
    await _run(t);
    await t.binding.handlePopRoute();
    await _run(t, 400);
    expect(find.text('Discard changes?'), findsNothing);
    await done(t);
  });

  testWidgets('an empty name is stopped before the server is asked', (t) async {
    server = _Server()..canEdit = true;
    await show(t, const CampusProfileScreen(), user);
    await t.enterText(find.byType(TextField).first, '');
    await _run(t, 300);
    await t.tap(find.text('Save campus profile'));
    await _run(t, 400);
    expect(find.text('Please enter the campus name.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets('the server\'s message for a field shows under that field', (
    t,
  ) async {
    server = _Server()
      ..canEdit = true
      ..errors = {
        'email': ['The email field must be a valid email address.'],
      };
    await show(t, const CampusProfileScreen(), user);
    await t.enterText(find.byType(TextField).first, 'Demo School 2');
    await _run(t, 300);
    await t.tap(find.text('Save campus profile'));
    await _run(t);
    expect(
      find.text('The email field must be a valid email address.'),
      findsWidgets,
    );
    await done(t);
  });

  testWidgets('no campus linked: a plain message, no form', (t) async {
    server = _Server()..noCampus = true;
    await show(t, const CampusProfileScreen(), user);
    expect(
      find.text('No school or college is linked to this login.'),
      findsOneWidget,
    );
    await done(t);
  });
}
