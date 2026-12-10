// Events on the phone: tabs, search, add / edit with the website's checks, registrations with attendance, delete.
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
import 'package:ptglobal_app/features/staff/events/event_registrations_screen.dart';
import 'package:ptglobal_app/features/staff/events/events_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canAdd = true;
  bool canEdit = true;
  bool canDelete = true;
  bool canRegistrations = true;
  bool canAttend = true;
  bool attendedNow = false;

  Map<String, dynamic> event(int id, String title, String status) => {
    'id': id,
    'title': title,
    'slug': 'ev-$id',
    'starts_at': '10 Dec 2026, 10:00',
    'ends_at': null,
    'place': 'Surat',
    'is_online': false,
    'fee': 'Free',
    'status': status,
    'status_label': status == 'published' ? 'Published' : 'Draft',
    'registered': 3,
    'capacity': 50,
    'banner_url': null,
  };

  Map<String, dynamic> full(int id, String title, String status) => {
    ...event(id, title, status),
    'excerpt': 'About it',
    'overview': 'Long text',
    'highlights': ['Talk', 'Quiz'],
    'attend_for': ['Students'],
    'hero_url': null,
    'starts_input': '2026-12-10T10:00',
    'ends_input': null,
    'venue': 'Surat',
    'online_url': null,
    'fee_type': 'free',
    'price': null,
    'currency_code': null,
    'certificate_enabled': false,
    'certificate_template_id': null,
    'meta_title': null,
    'meta_description': null,
    'closing_note': null,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    switch (o.path) {
      case '/console/events' when o.method == 'POST':
        lastBody = o.data;
        message = 'Event added successfully.';
      case '/console/events':
        final st = o.queryParameters['status'];
        data = {
          'counts': {'all': 2, 'published': 1, 'draft': 1},
          'can': {
            'add': canAdd,
            'edit': canEdit,
            'delete': canDelete,
            'registrations': canRegistrations,
            'attendance': canAttend,
          },
          'fee_types': [
            {'key': 'free', 'label': 'Free'},
            {'key': 'paid', 'label': 'Paid'},
          ],
          'statuses': [
            {'key': 'draft', 'label': 'Draft'},
            {'key': 'published', 'label': 'Published'},
          ],
          'certificate_templates': [
            {'id': 5, 'name': 'Gold'},
          ],
          'events': [
            if (st != 'draft') event(1, 'Open day', 'published'),
            if (st != 'published') event(2, 'Workshop', 'draft'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/events/1' when o.method == 'GET':
        data = {'event': full(1, 'Open day', 'published')};
      case '/console/events/1/update':
        lastBody = o.data;
        message = 'Event updated successfully.';
      case '/console/events/1' when o.method == 'DELETE':
        message = 'Event deleted successfully.';
      case '/console/events/1/registrations':
        data = {
          'event': {'id': 1, 'title': 'Open day', 'certificate_enabled': true},
          'can_attend': canAttend,
          'stats': {
            'total': 1,
            'attended': attendedNow ? 1 : 0,
            'spots_left': 49,
            'capacity': 50,
          },
          'registrations': [
            {
              'id': 9,
              'student': 'Riya Shah',
              'email': 'riya@x.test',
              'phone': '9000000001',
              'campus': 'Alpha School',
              'status': 'registered',
              'attended': attendedNow,
              'attended_at': attendedNow ? '10 Dec 2026, 11:00' : null,
              'has_certificate': false,
              'registered_at': '01 Dec 2026, 09:00',
            },
          ],
        };
      case '/console/events/1/registrations/9/attendance':
        attendedNow = !attendedNow;
        message = attendedNow ? 'Marked attended.' : 'Attendance cleared.';
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': message,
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

  const user = AuthUser(id: 1, name: 'E', permissions: {'event.view'});

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Events show only for event.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Events']);
  });

  testWidgets('the list shows tabs with counts; a tab asks the server', (
    t,
  ) async {
    server = _Server();
    await show(t, const EventsScreen(), user);
    expect(find.text('Open day'), findsOneWidget);
    expect(find.text('Workshop'), findsOneWidget);
    expect(find.text('3 / 50 registered'), findsWidgets);
    final draft = find.descendant(
      of: find.byType(AdmTabs),
      matching: find.text('Draft'),
    );
    await t.ensureVisible(draft);
    await t.tap(draft);
    await _run(t);
    expect(server.calls.any((c) => c.$3['status'] == 'draft'), isTrue);
    expect(find.text('Open day'), findsNothing);
    await done(t);
  });

  testWidgets('Add shows only with the permission', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const EventsScreen(), user);
    expect(find.byTooltip('Add event'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const EventsScreen(), user);
    expect(find.byTooltip('Add event'), findsOneWidget);
    await done(t);
  });

  testWidgets(
    'add: checked first, start picked, then sent as the website wants',
    (t) async {
      server = _Server();
      await show(t, const EventsScreen(), user);
      await t.tap(find.byTooltip('Add event'));
      await _run(t, 500);
      await t.tap(find.text('Save event'));
      await _run(t, 300);
      expect(find.text('Please enter the event title.'), findsOneWidget);
      await t.enterText(field('Event title'), 'New event');
      await t.tap(find.text('Save event'));
      await _run(t, 300);
      expect(find.text('Please set when the event starts.'), findsOneWidget);
      await t.ensureVisible(find.widgetWithText(AdmSelect, 'Starts'));
      await t.tap(
        find.descendant(
          of: find.widgetWithText(AdmSelect, 'Starts'),
          matching: find.byType(InkWell),
        ),
      );
      await _run(t, 500);
      await t.tap(find.text('OK'));
      await _run(t, 500);
      await t.tap(find.text('OK'));
      await _run(t, 500);
      await t.tap(find.text('Save event'));
      await _run(t, 300);
      expect(
        find.text('Enter the venue for an in-person event.'),
        findsOneWidget,
      );
      expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
      await t.ensureVisible(field('Venue'));
      await t.enterText(field('Venue'), 'Ahmedabad');
      await t.tap(find.text('Save event'));
      await _run(t);
      final f = _fields(server.lastBody);
      expect(f['title'], 'New event');
      expect(f['venue'], 'Ahmedabad');
      expect(f['is_online'], '0');
      expect(f['fee_type'], 'free');
      expect(f['status'], 'draft');
      expect(f['starts_at'], matches(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$'));
      expect(f['ends_at'], '');
      expect(f['certificate_enabled'], '0');
      await done(t);
    },
  );

  testWidgets('edit starts from the saved event; delete asks first', (t) async {
    server = _Server();
    await show(t, const EventsScreen(), user);
    await t.tap(find.text('Open day'));
    await _run(t, 600);
    expect(find.text('Edit event'), findsOneWidget);
    await t.enterText(field('Event title'), 'Open day 2');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final f = _fields(server.lastBody);
    expect(f['title'], 'Open day 2');
    expect(f['slug'], 'ev-1');
    expect(f['starts_at'], '2026-12-10T10:00');
    expect(f['status'], 'published');
    expect(jsonDecode(f['highlights_json']!), ['Talk', 'Quiz']);
    expect(jsonDecode(f['attend_for_json']!), ['Students']);
    await done(t);

    server = _Server();
    await show(t, const EventsScreen(), user);
    await t.tap(find.text('Open day'));
    await _run(t, 600);
    await t.ensureVisible(find.text('Delete event'));
    await t.tap(find.text('Delete event'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('registrations: attendance asks first, then marks', (t) async {
    server = _Server();
    await show(t, const EventsScreen(), user);
    await t.tap(find.text('Open day'));
    await _run(t, 600);
    await t.tap(find.text('Registrations'));
    await _run(t, 600);
    expect(find.text('Riya Shah'), findsOneWidget);
    expect(find.textContaining('riya@x.test'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await _run(t, 400);
    expect(find.text('Mark as attended?'), findsOneWidget);
    expect(server.calls.any((c) => c.$2.endsWith('/attendance')), isFalse);
    await t.tap(find.text('Mark attended'));
    await _run(t);
    expect(server.calls.any((c) => c.$2.endsWith('/attendance')), isTrue);
    expect(find.textContaining('Attended 10 Dec 2026'), findsOneWidget);
    await done(t);
  });

  testWidgets('without attendance permission the switch cannot be used', (
    t,
  ) async {
    server = _Server()..canAttend = false;
    await show(t, const EventRegistrationsScreen(id: 1), user);
    expect(find.text('Riya Shah'), findsOneWidget);
    final sw = t.widget<Switch>(find.byType(Switch));
    expect(sw.onChanged, isNull);
    await done(t);
  });

  testWidgets('a role that may not edit sees the event read-only', (t) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false
      ..canRegistrations = false;
    await show(t, const EventsScreen(), user);
    await t.tap(find.text('Open day'));
    await _run(t, 600);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete event'), findsNothing);
    expect(find.text('Registrations'), findsNothing);
    await done(t);
  });
}
