// The admin console's Page heroes page on the phone: the list, the pages still free to add,
// the website's suggested copy, the locked page on edit and the buttons that follow the permission.
// The admin console's Page heroes page on the phone: the list and filter, the two card kinds,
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
import 'package:ptglobal_app/features/staff/page_heroes/page_hero_form_screen.dart';
import 'package:ptglobal_app/features/staff/page_heroes/page_heroes_data.dart';
import 'package:ptglobal_app/features/staff/page_heroes/page_heroes_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canEdit = true;
  int free = 2;
  Object? lastBody;
  int? failStatus;

  Map<String, dynamic> hero() => {
    'id': 5,
    'page_key': 'about',
    'label': 'About Us',
    'title': 'About PT Global',
    'published': true,
    'updated_at': '01 Dec 2026 10:00',
    'image_url': null,
    'eyebrow': 'About',
    'description': 'Who we are.',
    'points': [
      {'icon': 'school', 'title': 'Learn', 'text': 'Daily'},
    ],
    'meta_title': 'About',
    'meta_description': 'About us.',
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
    if (o.path == '/console/page-heroes' && o.method == 'GET') {
      data = {
        'can': {'add': canEdit, 'edit': canEdit, 'delete': canEdit},
        'free_pages': free,
        'heroes': [hero()],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/page-heroes/options') {
      data = {
        'pages': [
          {'key': 'about', 'label': 'About Us', 'used': true},
          {'key': 'books', 'label': 'Books', 'used': false},
          {'key': 'events', 'label': 'Events', 'used': false},
        ],
        'defaults': {
          'books': {
            'eyebrow': 'Books',
            'title': 'Read more, learn more',
            'description': 'Books for every learner.',
            'meta_title': 'Books',
            'meta_description': 'Browse books.',
            'points': [
              {
                'icon': 'menu_book',
                'title': 'Study books',
                'text': 'All grades',
              },
            ],
          },
        },
      };
    } else if (o.path.startsWith('/console/page-heroes') && o.method != 'GET') {
      lastBody = o.data;
      if (failStatus != null) {
        status = failStatus!;
        errors = {
          'title': ['The title field is required.'],
        };
        message = 'Check the form.';
      } else {
        message = o.method == 'DELETE' ? 'Page hero deleted.' : 'Saved.';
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

  const user = AuthUser(id: 1, name: 'Editor', permissions: {'page_hero.view'});

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Page heroes show only for page_hero.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Page heroes']);
  });

  testWidgets('the list shows each page and its status', (t) async {
    server = _Server();
    await show(t, const PageHeroesScreen(), user);
    expect(find.text('About Us'), findsOneWidget);
    expect(find.text('About PT Global'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
    await done(t);
  });

  testWidgets('add shows only with page_hero.add and a page still free', (
    t,
  ) async {
    server = _Server()..canEdit = false;
    await show(t, const PageHeroesScreen(), user);
    expect(find.byTooltip('Add page hero'), findsNothing);
    await done(t);
    server = _Server()..free = 0;
    await show(t, const PageHeroesScreen(), user);
    expect(find.byTooltip('Add page hero'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const PageHeroesScreen(), user);
    expect(find.byTooltip('Add page hero'), findsOneWidget);
    await done(t);
  });

  testWidgets(
    'adding: only pages without a hero are listed and fill the copy',
    (t) async {
      server = _Server();
      await show(
        t,
        const PageHeroFormScreen(can: PageHeroCan(add: true)),
        user,
      );
      await t.tap(
        find.descendant(
          of: find.widgetWithText(AdmSelect, 'Page'),
          matching: find.byType(InkWell),
        ),
      );
      await _run(t, 400);
      expect(find.text('Books (books)'), findsOneWidget);
      expect(find.text('Events (events)'), findsOneWidget);
      expect(find.text('About Us (about)'), findsNothing);
      await t.tap(find.text('Books (books)'));
      await _run(t, 400);
      final title = t.widget<TextField>(field('Title'));
      expect(title.controller!.text, 'Read more, learn more');
      expect(
        t.widget<TextField>(field('Point 1 title')).controller!.text,
        'Study books',
      );
      await t.tap(find.text('Save page hero'));
      await _run(t);
      final f = {
        for (final e in (server.lastBody as FormData).fields) e.key: e.value,
      };
      expect(f['page_key'], 'books');
      expect(f['title'], 'Read more, learn more');
      expect(f['is_published'], '1');
      expect(jsonDecode(f['points']!), [
        {'icon': 'menu_book', 'title': 'Study books', 'text': 'All grades'},
      ]);
      await done(t);
    },
  );

  testWidgets('a page and a title are needed before the server is asked', (
    t,
  ) async {
    server = _Server();
    await show(t, const PageHeroFormScreen(can: PageHeroCan(add: true)), user);
    await t.tap(find.text('Save page hero'));
    await _run(t, 400);
    expect(find.text('Please choose the page.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets(
    'editing: the page is locked, a point with no title is left out',
    (t) async {
      server = _Server();
      await show(
        t,
        PageHeroFormScreen(
          hero: _Server().hero(),
          can: const PageHeroCan(edit: true),
        ),
        user,
      );
      expect(
        find.text('The page cannot change after it is made.'),
        findsOneWidget,
      );
      expect(find.text('About Us (about)'), findsOneWidget);
      await t.enterText(field('Title'), 'About us now');
      await _run(t, 300);
      await t.tap(find.text('Save changes'));
      await _run(t);
      expect(server.calls.last.$2, '/console/page-heroes/5/update');
      final f = {
        for (final e in (server.lastBody as FormData).fields) e.key: e.value,
      };
      expect(f['page_key'], 'about');
      expect(f['title'], 'About us now');
      expect((jsonDecode(f['points']!) as List).length, 1);
      await done(t);
    },
  );

  testWidgets('the server\'s message for a field shows when it refuses', (
    t,
  ) async {
    server = _Server()..failStatus = 422;
    await show(
      t,
      PageHeroFormScreen(
        hero: _Server().hero(),
        can: const PageHeroCan(edit: true),
      ),
      user,
    );
    await t.enterText(field('Title'), 'x');
    await _run(t, 300);
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(find.text('The title field is required.'), findsWidgets);
    await done(t);
  });

  testWidgets('read-only without edit; delete asks first', (t) async {
    server = _Server();
    await show(
      t,
      PageHeroFormScreen(hero: _Server().hero(), can: const PageHeroCan()),
      user,
    );
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete page hero'), findsNothing);
    await done(t);
    await show(
      t,
      PageHeroFormScreen(
        hero: _Server().hero(),
        can: const PageHeroCan(edit: true, delete: true),
      ),
      user,
    );
    await t.ensureVisible(find.text('Delete page hero'));
    await t.tap(find.text('Delete page hero'));
    await _run(t, 400);
    expect(find.text('Delete this page hero?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await done(t);
  });
}
