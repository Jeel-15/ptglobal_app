// Book categories on the phone: list, search, add / edit with the website's checks, delete.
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
import 'package:ptglobal_app/features/staff/book_categories/book_categories_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canAdd = true;
  bool canEdit = true;
  bool canDelete = true;
  bool refuseDelete = false;

  Map<String, dynamic> cat(int id, String name, int books) => {
    'id': id,
    'name': name,
    'slug': 'cat-$id',
    'code': 'c$id',
    'description': 'About $name',
    'sequence': id,
    'status': 1,
    'books': books,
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
      case '/console/book-categories' when o.method == 'POST':
        lastBody = o.data;
        message = 'Book category added successfully.';
      case '/console/book-categories':
        final q = o.queryParameters['search'];
        data = {
          'total': 2,
          'can': {'add': canAdd, 'edit': canEdit, 'delete': canDelete},
          'categories': [
            if (q == null || 'Science'.contains(q)) cat(2, 'Science', 3),
            if (q == null || 'Maths'.contains(q)) cat(1, 'Maths', 1),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/book-categories/1/update':
        lastBody = o.data;
        message = 'Book category updated successfully.';
      case '/console/book-categories/1' when o.method == 'DELETE':
        if (refuseDelete) {
          status = 422;
          message = 'Cannot delete this category because books are using it.';
        } else {
          message = 'Book category deleted successfully.';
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

  const user = AuthUser(id: 1, name: 'B', permissions: {'book_category.view'});

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Book categories show only for book_category.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Book categories']);
  });

  testWidgets('the list shows book counts; search asks the server', (t) async {
    server = _Server();
    await show(t, const BookCategoriesScreen(), user);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('3 books'), findsOneWidget);
    expect(find.text('1 book'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Maths');
    await _run(t, 1200);
    expect(server.calls.any((c) => c.$3['search'] == 'Maths'), isTrue);
    expect(find.text('Science'), findsNothing);
    await done(t);
  });

  testWidgets('Add shows only with the permission', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const BookCategoriesScreen(), user);
    expect(find.byTooltip('Add book category'), findsNothing);
    await done(t);
  });

  testWidgets('add: checked first, then sent as the website wants', (t) async {
    server = _Server();
    await show(t, const BookCategoriesScreen(), user);
    await t.tap(find.byTooltip('Add book category'));
    await _run(t, 500);
    await t.tap(find.text('Save book category'));
    await _run(t, 300);
    expect(find.text('Please enter the category name.'), findsOneWidget);
    await t.enterText(field('Name'), 'History');
    await t.tap(find.text('Save book category'));
    await _run(t, 300);
    expect(find.text('Sequence must be 0 to 9999.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await t.enterText(field('Sequence'), '4');
    await t.tap(find.text('Save book category'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['name'], 'History');
    expect(b['sequence'], 4);
    expect(b['status'], 1);
    await done(t);
  });

  testWidgets('edit starts from the saved category; delete asks first', (
    t,
  ) async {
    server = _Server();
    await show(t, const BookCategoriesScreen(), user);
    await t.tap(find.text('Maths'));
    await _run(t, 500);
    expect(find.text('Edit book category'), findsOneWidget);
    await t.enterText(field('Name'), 'Maths B');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['name'], 'Maths B');
    expect(b['slug'], 'cat-1');
    expect(b['code'], 'c1');
    expect(b['sequence'], 1);
    await done(t);

    server = _Server();
    await show(t, const BookCategoriesScreen(), user);
    await t.tap(find.text('Maths'));
    await _run(t, 500);
    await t.ensureVisible(find.text('Delete book category'));
    await t.tap(find.text('Delete book category'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('the server refusing a delete (books use it) is shown', (
    t,
  ) async {
    server = _Server()..refuseDelete = true;
    await show(t, const BookCategoriesScreen(), user);
    await t.tap(find.text('Maths'));
    await _run(t, 500);
    await t.ensureVisible(find.text('Delete book category'));
    await t.tap(find.text('Delete book category'));
    await _run(t, 400);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(find.textContaining('Cannot delete this category'), findsOneWidget);
    await done(t);
  });

  testWidgets('a role that may not edit sees the category read-only', (
    t,
  ) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false;
    await show(t, const BookCategoriesScreen(), user);
    await t.tap(find.text('Maths'));
    await _run(t, 500);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete book category'), findsNothing);
    await done(t);
  });
}
