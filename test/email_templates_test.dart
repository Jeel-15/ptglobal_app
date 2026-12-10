// The admin console's Email templates page on the phone: the list, the event codes and variables,
// the website's rules before a save and the buttons that follow the permission.
// The admin console's Email templates page on the phone: the list, the event codes and variables,
// the website's rules before a save and the buttons that follow the permission.
// The admin console's Email templates page on the phone: the list and filter, the two card kinds,
// the website's rules before a save, and the buttons that follow the permission.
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
import 'package:ptglobal_app/features/staff/email_templates/email_template_form_screen.dart';
import 'package:ptglobal_app/features/staff/email_templates/email_templates_data.dart';
import 'package:ptglobal_app/features/staff/email_templates/email_templates_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canEdit = true;
  Object? lastBody;
  int? failStatus;

  Map<String, dynamic> tpl() => {
    'id': 3,
    'name': 'Payment mail',
    'code': 'payment_success',
    'trigger_label': 'Payment success',
    'subject': 'Paid {{amount}}',
    'status': 1,
    'body': '<p>Thanks {{student_name}}</p>',
    'cc': null,
    'bcc': null,
    'remarks': null,
    'attachment_name': 'guide.pdf',
    'attachment_url': 'http://x/guide.pdf',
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
    Map<String, dynamic> meta = {};
    Map<String, dynamic>? errors;
    if (o.path == '/console/email-templates' && o.method == 'GET') {
      data = {
        'total': 1,
        'can': {'add': canEdit, 'edit': canEdit, 'delete': canEdit},
        'templates': [tpl()],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/email-templates/options') {
      data = {
        'triggers': [
          {'code': 'payment_success', 'label': 'Payment success'},
          {'code': 'otp_verify', 'label': 'OTP - email verify'},
        ],
        'groups': [
          {
            'key': 'student',
            'label': 'Student',
            'vars': [
              {'key': 'student_name', 'label': 'Student full name'},
            ],
          },
        ],
        'by_trigger': {
          'payment_success': ['amount'],
        },
      };
    } else if (o.path == '/console/email-templates/3' && o.method == 'GET') {
      data = {'template': tpl(), 'can': {}};
    } else if (o.path.startsWith('/console/email-templates') &&
        o.method != 'GET') {
      lastBody = o.data;
      if (failStatus != null) {
        status = failStatus!;
        errors = {
          'code': ['This event code is already used by another template.'],
        };
        message = 'Check the form.';
      } else {
        message = o.method == 'DELETE' ? 'Email template deleted.' : 'Saved.';
      }
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status < 400,
        'message': message,
        'data': data,
        'meta': meta,
        'errors': ?errors,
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
    id: 1,
    name: 'Editor',
    permissions: {'email_template.view'},
  );

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  Map<String, String> sent() => {
    for (final e in (server.lastBody as FormData).fields) e.key: e.value,
  };

  test('Email templates show only for email_template.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Email templates']);
  });

  testWidgets('the list shows name, subject, code and event', (t) async {
    server = _Server();
    await show(t, const EmailTemplatesScreen(), user);
    expect(find.text('Payment mail'), findsOneWidget);
    expect(find.text('Paid {{amount}}'), findsOneWidget);
    expect(find.text('payment_success'), findsOneWidget);
    expect(find.text('Payment success'), findsOneWidget);
    await done(t);
  });

  testWidgets('add shows only with email_template.add', (t) async {
    server = _Server()..canEdit = false;
    await show(t, const EmailTemplatesScreen(), user);
    expect(find.byTooltip('Add email template'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const EmailTemplatesScreen(), user);
    expect(find.byTooltip('Add email template'), findsOneWidget);
    await done(t);
  });

  testWidgets('the website\'s rules are checked before the server is asked', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const EmailTemplateFormScreen(can: EmailTemplateCan(add: true)),
      user,
    );
    await t.tap(find.text('Save email template'));
    await _run(t, 400);
    expect(find.text('Please enter template name.'), findsOneWidget);
    await t.enterText(field('Template name'), 'Mine');
    await t.tap(find.text('Save email template'));
    await _run(t, 400);
    expect(find.text('Please enter or select an event code.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets(
    'a known event fills the name; a variable goes in at the cursor',
    (t) async {
      server = _Server();
      await show(
        t,
        const EmailTemplateFormScreen(can: EmailTemplateCan(add: true)),
        user,
      );
      await t.tap(
        find.descendant(
          of: find.widgetWithText(AdmSelect, 'Event code'),
          matching: find.byType(InkWell),
        ),
      );
      await _run(t, 400);
      await t.tap(find.text('OTP - email verify (otp_verify)'));
      await _run(t, 400);
      expect(
        t.widget<TextField>(field('Template name')).controller!.text,
        'OTP - email verify',
      );
      await t.enterText(field('Subject'), 'Hello ');
      await t.enterText(field('Body (HTML)'), '<p>Hi</p>');
      await _run(t, 200);
      await t.tap(find.text('Insert variable'));
      await _run(t, 400);
      await t.tap(find.text('{{student_name}}'));
      await _run(t, 400);
      final body = t.widget<TextField>(field('Body (HTML)')).controller!.text;
      expect(body, contains('{{student_name}}'));
      await t.tap(find.text('Save email template'));
      await _run(t);
      expect(sent()['code'], 'otp_verify');
      expect(sent()['subject'], 'Hello');
      expect(sent()['status'], '1');
      expect(sent().containsKey('remove_attachment'), isFalse);
      await done(t);
    },
  );

  testWidgets('a new code typed by hand becomes snake_case', (t) async {
    server = _Server();
    await show(
      t,
      const EmailTemplateFormScreen(can: EmailTemplateCan(add: true)),
      user,
    );
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Event code'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 400);
    await t.enterText(find.byType(TextField).last, 'Welcome Back');
    await _run(t, 400);
    await t.tap(find.textContaining('Welcome Back').last);
    await _run(t, 400);
    expect(find.text('welcome_back'), findsOneWidget);
    await done(t);
  });

  testWidgets('editing loads the whole template and can take the file off', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const EmailTemplateFormScreen(id: 3, can: EmailTemplateCan(edit: true)),
      user,
    );
    expect(
      t.widget<TextField>(field('Body (HTML)')).controller!.text,
      '<p>Thanks {{student_name}}</p>',
    );
    expect(find.text('guide.pdf'), findsOneWidget);
    await t.ensureVisible(find.text('Remove file'));
    await t.tap(find.text('Remove file'));
    await _run(t, 300);
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(server.calls.last.$2, '/console/email-templates/3/update');
    expect(sent()['remove_attachment'], '1');
    expect(sent()['code'], 'payment_success');
    await done(t);
  });

  testWidgets('the server\'s message shows when it refuses', (t) async {
    server = _Server()..failStatus = 422;
    await show(
      t,
      const EmailTemplateFormScreen(id: 3, can: EmailTemplateCan(edit: true)),
      user,
    );
    await t.enterText(field('Subject'), 'New subject');
    await _run(t, 300);
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(
      find.text('This event code is already used by another template.'),
      findsWidgets,
    );
    await done(t);
  });

  testWidgets('read-only without edit; delete asks first', (t) async {
    server = _Server();
    await show(
      t,
      const EmailTemplateFormScreen(id: 3, can: EmailTemplateCan()),
      user,
    );
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Insert variable'), findsNothing);
    expect(find.text('Delete email template'), findsNothing);
    await done(t);
    await show(
      t,
      const EmailTemplateFormScreen(
        id: 3,
        can: EmailTemplateCan(edit: true, delete: true),
      ),
      user,
    );
    await t.ensureVisible(find.text('Delete email template'));
    await t.tap(find.text('Delete email template'));
    await _run(t, 400);
    expect(find.text('Delete this email template?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await done(t);
  });
}
