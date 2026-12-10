// Certificate templates on the phone: list, search, add / edit with the website's checks, delete.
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
import 'package:ptglobal_app/features/staff/certificate_templates/certificate_templates_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canEdit = true;
  bool canDelete = true;
  bool canAdd = true;
  bool refuseDelete = false;

  Map<String, dynamic> tpl(int id, String name, {bool def = false}) => {
    'id': id,
    'name': name,
    'code': 'T$id',
    'orientation': 'landscape',
    'orientation_label': 'A4 Landscape (horizontal)',
    'holder': 'student',
    'holder_label': 'Student',
    'background_url': null,
    'is_default': def,
    'status': 1,
    'remarks': 'Note $id',
    'source': 'manual',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    var message = 'ok';
    var status = 200;
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    switch (o.path) {
      case '/console/certificate-templates' when o.method == 'POST':
        lastBody = o.data;
        message = 'Certificate template added.';
      case '/console/certificate-templates':
        final q = o.queryParameters['search'];
        data = {
          'total': 2,
          'can': {'add': canAdd, 'edit': canEdit, 'delete': canDelete},
          'orientations': [
            {'key': 'portrait', 'label': 'A4 Portrait (vertical)'},
            {'key': 'landscape', 'label': 'A4 Landscape (horizontal)'},
          ],
          'holders': [
            {'key': 'student', 'label': 'Student'},
            {'key': 'teacher', 'label': 'Teacher'},
          ],
          'templates': [
            if (q == null || 'Gold'.contains(q)) tpl(2, 'Gold', def: true),
            if (q == null || 'Silver'.contains(q)) tpl(1, 'Silver'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/certificate-templates/1/update':
      case '/console/certificate-templates/2/update':
        lastBody = o.data;
        message = 'Certificate template updated.';
      case '/console/certificate-templates/1' when o.method == 'DELETE':
        if (refuseDelete) {
          status = 422;
          message =
              'Default template cannot be deleted. Set another default first.';
        } else {
          message = 'Certificate template deleted.';
        }
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status < 400,
        'message': message,
        'data': data,
        'meta': meta,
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

Map<String, String> _fields(Object? body) => {
  for (final f in (body as FormData).fields) f.key: f.value,
};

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
    id: 1,
    name: 'C',
    permissions: {'certificate_template.view'},
  );

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Certificate templates show only for certificate_template.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Certificate templates']);
  });

  testWidgets('the list shows badges; search asks the server', (t) async {
    server = _Server();
    await show(t, const CertificateTemplatesScreen(), user);
    expect(find.text('Gold'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Silver'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Silver');
    await _run(t, 1200);
    expect(server.calls.any((c) => c.$3['search'] == 'Silver'), isTrue);
    expect(find.text('Gold'), findsNothing);
    await done(t);
  });

  testWidgets('Add shows only with the permission', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const CertificateTemplatesScreen(), user);
    expect(find.byTooltip('Add certificate template'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const CertificateTemplatesScreen(), user);
    expect(find.byTooltip('Add certificate template'), findsOneWidget);
    await done(t);
  });

  testWidgets('add: checked first, then sent as the website wants', (t) async {
    server = _Server();
    await show(t, const CertificateTemplatesScreen(), user);
    await t.tap(find.byTooltip('Add certificate template'));
    await _run(t, 500);
    await t.tap(find.text('Save certificate template'));
    await _run(t, 300);
    expect(find.text('Please enter the name.'), findsOneWidget);
    await t.enterText(field('Name'), 'Bronze');
    await t.tap(find.text('Save certificate template'));
    await _run(t, 300);
    expect(find.text('Please enter the code.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await t.enterText(field('Code'), 'bronze');
    await t.tap(find.text('Save certificate template'));
    await _run(t);
    final f = _fields(server.lastBody);
    expect(f['name'], 'Bronze');
    expect(f['code'], 'BRONZE');
    expect(f['orientation'], 'portrait');
    expect(f['holder'], 'student');
    expect(f['is_default'], '0');
    expect(f['status'], '1');
    expect(f.containsKey('remove_background'), isFalse);
    await done(t);
  });

  testWidgets('edit starts from the saved template; delete asks first', (
    t,
  ) async {
    server = _Server();
    await show(t, const CertificateTemplatesScreen(), user);
    await t.tap(find.text('Silver'));
    await _run(t, 500);
    expect(find.text('Edit certificate template'), findsOneWidget);
    await t.enterText(field('Name'), 'Silver 2');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final f = _fields(server.lastBody);
    expect(f['name'], 'Silver 2');
    expect(f['code'], 'T1');
    expect(f['orientation'], 'landscape');
    expect(f['remarks'], 'Note 1');
    await done(t);

    server = _Server();
    await show(t, const CertificateTemplatesScreen(), user);
    await t.tap(find.text('Silver'));
    await _run(t, 500);
    await t.ensureVisible(find.text('Delete certificate template'));
    await t.tap(find.text('Delete certificate template'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('the server refusing a delete (default template) is shown', (
    t,
  ) async {
    server = _Server()..refuseDelete = true;
    await show(t, const CertificateTemplatesScreen(), user);
    await t.tap(find.text('Silver'));
    await _run(t, 500);
    await t.ensureVisible(find.text('Delete certificate template'));
    await t.tap(find.text('Delete certificate template'));
    await _run(t, 400);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(
      find.textContaining('Default template cannot be deleted'),
      findsOneWidget,
    );
    expect(find.text('Edit certificate template'), findsOneWidget);
    await done(t);
  });

  testWidgets('a role that may not edit sees the template read-only', (
    t,
  ) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false;
    await show(t, const CertificateTemplatesScreen(), user);
    await t.tap(find.text('Silver'));
    await _run(t, 500);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete certificate template'), findsNothing);
    expect(find.text('Choose picture'), findsNothing);
    await done(t);
  });
}
