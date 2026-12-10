// Books on the phone: filters, search, add / edit with the website's checks, purchases, delete.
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
import 'package:ptglobal_app/features/staff/books/books_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canAdd = true;
  bool canEdit = true;
  bool canDelete = true;
  bool canPurchases = true;

  Map<String, dynamic> book(int id, String title, int cat, String status) => {
    'id': id,
    'title': title,
    'slug': 'bk-$id',
    'category': cat == 1 ? 'Science' : 'Maths',
    'category_id': cat,
    'fee': id == 2 ? 'INR 50.00' : 'Free',
    'is_paid': id == 2,
    'status': status,
    'status_label': status == 'published' ? 'Published' : 'Draft',
    'purchases': 4,
    'cover_url': null,
  };

  Map<String, dynamic> full(int id, String title, int cat, String status) => {
    ...book(id, title, cat, status),
    'publisher_name': 'Pub',
    'author_name': 'Auth',
    'excerpt': 'Short',
    'description': 'Long',
    'has_file': true,
    'fee_type': id == 2 ? 'paid' : 'free',
    'price': id == 2 ? 50.0 : null,
    'currency_code': id == 2 ? 'INR' : null,
    'is_featured': false,
    'sort_order': 3,
    'grade_id': 7,
    'subject_id': null,
    'meta_title': null,
    'meta_description': null,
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
      case '/console/books' when o.method == 'POST':
        lastBody = o.data;
        message = 'Book added successfully.';
      case '/console/books':
        final cat = o.queryParameters['category_id'];
        data = {
          'total': 2,
          'can': {
            'add': canAdd,
            'edit': canEdit,
            'delete': canDelete,
            'purchases': canPurchases,
          },
          'fee_types': [
            {'key': 'free', 'label': 'Free'},
            {'key': 'paid', 'label': 'Paid'},
          ],
          'statuses': [
            {'key': 'draft', 'label': 'Draft'},
            {'key': 'published', 'label': 'Published'},
          ],
          'categories': [
            {'id': 1, 'name': 'Science'},
            {'id': 2, 'name': 'Maths'},
          ],
          'grades': [
            {'id': 7, 'name': 'Class 7'},
          ],
          'subjects': [
            {'id': 3, 'name': 'Physics'},
          ],
          'books': [
            if (cat == null || cat == 1)
              book(1, 'Cell Biology', 1, 'published'),
            if (cat == null || cat == 2) book(2, 'Algebra Basics', 2, 'draft'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/books/1' when o.method == 'GET':
        data = {'book': full(1, 'Cell Biology', 1, 'published')};
      case '/console/books/2' when o.method == 'GET':
        data = {'book': full(2, 'Algebra Basics', 2, 'draft')};
      case '/console/books/1/update':
        lastBody = o.data;
        message = 'Book updated successfully.';
      case '/console/books/1' when o.method == 'DELETE':
        message = 'Book deleted successfully.';
      case '/console/books/1/purchases':
        data = {
          'book': {'id': 1, 'title': 'Cell Biology'},
          'stats': {'paid': 1, 'pending': 0},
          'purchases': [
            {
              'id': 5,
              'buyer': 'Riya Buyer',
              'email': 'riya@x.test',
              'phone': '9000003333',
              'campus': 'Alpha School',
              'status': 'paid',
              'paid_at': '05 Dec 2026, 10:00',
              'method': 'razorpay',
            },
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 1};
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

  const user = AuthUser(id: 1, name: 'B', permissions: {'book.view'});

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Books show only for book.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Books']);
  });

  testWidgets('the list shows badges; a category filter asks the server', (
    t,
  ) async {
    server = _Server();
    await show(t, const BooksScreen(), user);
    expect(find.text('Cell Biology'), findsOneWidget);
    expect(find.text('Algebra Basics'), findsOneWidget);
    expect(find.text('INR 50.00'), findsOneWidget);
    await t.tap(find.text('Category'));
    await _run(t, 400);
    await t.tap(find.text('Maths').last);
    await _run(t);
    expect(server.calls.any((c) => c.$3['category_id'] == 2), isTrue);
    expect(find.text('Cell Biology'), findsNothing);
    await done(t);
  });

  testWidgets('Add shows only with the permission', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const BooksScreen(), user);
    expect(find.byTooltip('Add book'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const BooksScreen(), user);
    expect(find.byTooltip('Add book'), findsOneWidget);
    await done(t);
  });

  testWidgets(
    'add: category, title and the PDF are needed before anything is sent',
    (t) async {
      server = _Server();
      await show(t, const BooksScreen(), user);
      await t.tap(find.byTooltip('Add book'));
      await _run(t, 500);
      await t.tap(find.text('Save book'));
      await _run(t, 300);
      expect(find.text('Please select a category.'), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.widgetWithText(AdmSelect, 'Category'),
          matching: find.byType(InkWell),
        ),
      );
      await _run(t, 500);
      await t.tap(find.text('Science').last);
      await _run(t, 400);
      await t.tap(find.text('Save book'));
      await _run(t, 300);
      expect(find.text('Please enter the title.'), findsOneWidget);
      await t.enterText(field('Title'), 'New book');
      await t.tap(find.text('Save book'));
      await _run(t, 300);
      expect(
        find.textContaining('Upload the PDF that readers will open'),
        findsWidgets,
      );
      expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
      await done(t);
    },
  );

  testWidgets('edit starts from the saved book; the PDF is not needed again', (
    t,
  ) async {
    server = _Server();
    await show(t, const BooksScreen(), user);
    await t.tap(find.text('Cell Biology'));
    await _run(t, 600);
    expect(find.text('Edit book'), findsOneWidget);
    expect(find.text('A PDF is uploaded'), findsOneWidget);
    expect(find.text('Class 7'), findsOneWidget);
    await t.enterText(field('Title'), 'Cell Biology 2');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final f = _fields(server.lastBody);
    expect(f['title'], 'Cell Biology 2');
    expect(f['book_category_id'], '1');
    expect(f['fee_type'], 'free');
    expect(f['price'], '');
    expect(f['status'], 'published');
    expect(f['grade_id'], '7');
    expect(f['subject_id'], '');
    expect(f['sort_order'], '3');
    expect((server.lastBody as FormData).files, isEmpty);
    await done(t);
  });

  testWidgets('a paid book needs a price', (t) async {
    server = _Server();
    await show(t, const BooksScreen(), user);
    await t.tap(find.text('Algebra Basics'));
    await _run(t, 600);
    // the saved book is paid with a price
    await t.ensureVisible(field('Price'));
    expect(find.text('Price'), findsOneWidget);
    await t.enterText(field('Price'), '0');
    await t.tap(find.text('Save changes'));
    await _run(t, 300);
    expect(
      find.text('Enter a price between 1 and 999999 for a paid book.'),
      findsOneWidget,
    );
    await done(t);
  });

  testWidgets('delete asks first', (t) async {
    server = _Server();
    await show(t, const BooksScreen(), user);
    await t.tap(find.text('Cell Biology'));
    await _run(t, 600);
    await t.ensureVisible(find.text('Delete book'));
    await t.tap(find.text('Delete book'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('purchases show who bought the book', (t) async {
    server = _Server();
    await show(t, const BooksScreen(), user);
    await t.tap(find.text('Cell Biology'));
    await _run(t, 600);
    await t.tap(find.text('Purchases'));
    await _run(t, 600);
    expect(find.text('Riya Buyer'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    await done(t);
  });

  testWidgets('a role that may not edit sees the book read-only', (t) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false
      ..canPurchases = false;
    await show(t, const BooksScreen(), user);
    await t.tap(find.text('Cell Biology'));
    await _run(t, 600);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete book'), findsNothing);
    expect(find.text('Purchases'), findsNothing);
    expect(find.text('Replace PDF'), findsNothing);
    await done(t);
  });
}
