// The admin console's Contact inquiries and Art inquiries pages on the phone: the tabs and filters,
// the status and note, and the buttons that follow the permission.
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
import 'package:ptglobal_app/features/staff/art_inquiries/art_inquiries_screen.dart';
import 'package:ptglobal_app/features/staff/contact_inquiries/contact_inquiries_data.dart';
import 'package:ptglobal_app/features/staff/contact_inquiries/contact_inquiries_screen.dart';
import 'package:ptglobal_app/features/staff/contact_inquiries/contact_inquiry_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canEdit = true;
  bool canDelete = true;
  Object? lastBody;
  int? failStatus;

  Map<String, dynamic> one(int id, String name, String status) => {
    'id': id,
    'name': name,
    'email': '${name.split(' ').first.toLowerCase()}@x.test',
    'phone': '9876543210',
    'subject': 'support',
    'subject_label': 'Support',
    'status': status,
    'status_label': status == 'new' ? 'New' : 'Read',
    'created_at': '08 Dec 2026, 10:00 AM',
    'preview': 'Please help me.',
    'message': 'Please help me with my certificate.',
    'admin_note': null,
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
    final p = o.path;
    if (p == '/console/contact-inquiries' && o.method == 'GET') {
      final st = o.queryParameters['status'];
      data = {
        'counts': {'all': 2, 'new': 1, 'read': 1, 'replied': 0, 'closed': 0},
        'can': {'edit': canEdit, 'delete': canDelete},
        'statuses': [],
        'subjects': [
          {'key': 'support', 'label': 'Support'},
          {'key': 'contest', 'label': 'Contest'},
        ],
        'inquiries': [
          if (st != 'read') one(1, 'Asha Shah', 'new'),
          if (st != 'new') one(2, 'Ravi Patel', 'read'),
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    } else if (p == '/console/contact-inquiries/1' && o.method == 'GET') {
      data = {'inquiry': one(1, 'Asha Shah', canEdit ? 'read' : 'new')};
    } else if (p.startsWith('/console/contact-inquiries') &&
        o.method != 'GET') {
      lastBody = o.data;
      if (failStatus != null) {
        status = failStatus!;
        errors = {
          'status': ['The selected status is invalid.'],
        };
        message = 'Check the form.';
      } else {
        message = o.method == 'DELETE'
            ? 'Inquiry deleted.'
            : 'Inquiry updated.';
      }
    } else if (p == '/console/art-inquiries' && o.method == 'GET') {
      data = {
        'can': {'delete': canDelete},
        'inquiries': [
          {
            'id': 9,
            'name': 'Buyer One',
            'email': 'b@x.test',
            'phone': '9000000000',
            'message': 'What is the price?',
            'contest': 'Spring Art',
            'contest_code': 'ART1',
            'created_at': '07 Dec 2026, 18:00',
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (p.startsWith('/console/art-inquiries') && o.method == 'DELETE') {
      message = 'Inquiry deleted successfully.';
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
    permissions: {'contact_inquiry.view', 'contest.view'},
  );

  test('the two inquiry pages show for their own permissions', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(
      permittedModules(
        const AuthUser(id: 2, name: 'P', permissions: {'contact_inquiry.view'}),
      ).map((m) => m.id),
      ['Contact inquiries'],
    );
    expect(
      permittedModules(
        const AuthUser(id: 3, name: 'P', permissions: {'contest.view'}),
      ).map((m) => m.id),
      contains('Art inquiries'),
    );
  });

  testWidgets(
    'the list shows the tabs with counts and the Read filter narrows it',
    (t) async {
      server = _Server();
      await show(t, const ContactInquiriesScreen(), user);
      expect(find.text('Asha Shah'), findsOneWidget);
      expect(find.text('Ravi Patel'), findsOneWidget);
      await t.ensureVisible(find.text('Read').first);
      await t.tap(find.text('Read').first);
      await _run(t);
      expect(find.text('Asha Shah'), findsNothing);
      expect(server.calls.any((c) => c.$3['status'] == 'read'), isTrue);
      await done(t);
    },
  );

  testWidgets('the subject filter is sent to the server', (t) async {
    server = _Server();
    await show(t, const ContactInquiriesScreen(), user);
    await t.tap(find.text('Subject'));
    await _run(t, 400);
    await t.tap(find.text('Contest').last);
    await _run(t);
    expect(server.calls.any((c) => c.$3['subject'] == 'contest'), isTrue);
    await done(t);
  });

  testWidgets('a role that may edit changes the status and note', (t) async {
    server = _Server();
    await show(
      t,
      const ContactInquiryScreen(id: 1, can: InquiryCan(edit: true)),
      user,
    );
    expect(find.text('Please help me with my certificate.'), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Status'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 400);
    await t.tap(find.text('Replied'));
    await _run(t, 400);
    await t.enterText(
      find.descendant(
        of: find.widgetWithText(AdmInput, 'Admin note (private)'),
        matching: find.byType(TextField),
      ),
      'Called back',
    );
    await _run(t, 300);
    await t.tap(find.text('Save'));
    await _run(t);
    expect(server.calls.last.$2, '/console/contact-inquiries/1/update');
    final body = server.lastBody as Map;
    expect(body['status'], 'replied');
    expect(body['admin_note'], 'Called back');
    await done(t);
  });

  testWidgets('without edit the inquiry is read-only; delete asks first', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContactInquiryScreen(id: 1, can: InquiryCan()), user);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Delete inquiry'), findsNothing);
    await done(t);
    await show(
      t,
      const ContactInquiryScreen(id: 1, can: InquiryCan(delete: true)),
      user,
    );
    await t.ensureVisible(find.text('Delete inquiry'));
    await t.tap(find.text('Delete inquiry'));
    await _run(t, 400);
    expect(find.text('Delete this inquiry?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await done(t);
  });

  testWidgets('the server\'s message shows when it refuses', (t) async {
    server = _Server()..failStatus = 422;
    await show(
      t,
      const ContactInquiryScreen(id: 1, can: InquiryCan(edit: true)),
      user,
    );
    await t.enterText(
      find.descendant(
        of: find.widgetWithText(AdmInput, 'Admin note (private)'),
        matching: find.byType(TextField),
      ),
      'x',
    );
    await _run(t, 300);
    await t.tap(find.text('Save'));
    await _run(t);
    expect(find.text('The selected status is invalid.'), findsWidgets);
    await done(t);
  });

  testWidgets(
    'art inquiries: delete shows only with contest.delete and asks first',
    (t) async {
      server = _Server()..canDelete = false;
      await show(t, const ArtInquiriesScreen(), user);
      expect(find.text('Buyer One'), findsOneWidget);
      expect(find.text('What is the price?'), findsOneWidget);
      expect(find.byTooltip('Delete inquiry'), findsNothing);
      await done(t);
      server = _Server();
      await show(t, const ArtInquiriesScreen(), user);
      await t.tap(find.byTooltip('Delete inquiry'));
      await _run(t, 400);
      expect(find.text('Delete this inquiry?'), findsOneWidget);
      await t.tap(find.text('Delete').last);
      await _run(t);
      expect(
        server.calls.any(
          (c) => c.$1 == 'DELETE' && c.$2 == '/console/art-inquiries/9',
        ),
        isTrue,
      );
      await done(t);
    },
  );
}
