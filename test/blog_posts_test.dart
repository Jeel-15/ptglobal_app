// Blog posts on the phone: tabs, search, add / edit with the website's checks, Approve / Reject, delete.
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
import 'package:ptglobal_app/features/staff/blog_posts/blog_posts_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canAdd = true;
  bool canEdit = true;
  bool canDelete = true;
  bool canApprove = true;
  bool canReject = true;

  Map<String, dynamic> post(int id, String title, String status) => {
    'id': id,
    'title': title,
    'category': 'Insights',
    'source': id == 2 ? 'Educator — Asha' : 'Admin',
    'by_educator': id == 2,
    'status': status,
    'status_label': switch (status) {
      'pending_review' => 'Pending review',
      'published' => 'Published',
      _ => 'Draft',
    },
    'created': '01 Dec 2026',
    'cover_url': null,
  };

  Map<String, dynamic> full(int id, String title, String status) => {
    ...post(id, title, status),
    'slug': 'slug-$id',
    'excerpt': 'About $title',
    'author_name': 'Asha',
    'author_role': 'Teacher',
    'author_photo_url': null,
    'hero_url': null,
    'side_url': null,
    'grid_urls': <String>[],
    'lead': ['First paragraph', 'Second paragraph'],
    'box_title': '',
    'box_text': '',
    'points_left': <String>[],
    'points_right': <String>[],
    'box_note': '',
    'after': '',
    'pull': '',
    'later': '',
    'close': ['Bye'],
    'bio': '',
    'tags': ['one', 'two'],
    'rejection_reason': null,
    'meta_title': null,
    'meta_description': null,
    'read_minutes': 4,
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
    Map<String, dynamic> can() => {
      'add': canAdd,
      'edit': canEdit,
      'delete': canDelete,
      'approve': canApprove,
      'reject': canReject,
    };
    switch (o.path) {
      case '/console/blog-posts' when o.method == 'POST':
        lastBody = o.data;
        message = 'Blog post added successfully.';
      case '/console/blog-posts':
        final st = o.queryParameters['status'];
        data = {
          'counts': {
            'all': 2,
            'pending_review': 1,
            'published': 1,
            'draft': 0,
            'rejected': 0,
          },
          'can': can(),
          'statuses': [
            {'key': 'draft', 'label': 'Draft'},
            {'key': 'pending_review', 'label': 'Pending review'},
            {'key': 'published', 'label': 'Published'},
            {'key': 'rejected', 'label': 'Rejected'},
          ],
          'posts': [
            if (st == null || st == 'published')
              post(1, 'Alpha post', 'published'),
            if (st == null || st == 'pending_review')
              post(2, 'Beta story', 'pending_review'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/blog-posts/1' when o.method == 'GET':
        data = {'post': full(1, 'Alpha post', 'published'), 'can': can()};
      case '/console/blog-posts/2' when o.method == 'GET':
        data = {'post': full(2, 'Beta story', 'pending_review'), 'can': can()};
      case '/console/blog-posts/1/update':
        lastBody = o.data;
        message = 'Blog post updated successfully.';
      case '/console/blog-posts/2/approve':
        message = 'Post approved and published.';
      case '/console/blog-posts/2/reject':
        lastBody = o.data;
        message = 'Post rejected.';
      case '/console/blog-posts/1' when o.method == 'DELETE':
        message = 'Blog post deleted successfully.';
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

  const user = AuthUser(id: 1, name: 'B', permissions: {'blog_post.view'});

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Blog posts show only for blog_post.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Blog posts']);
  });

  testWidgets('the list shows status tabs with counts; a tab asks the server', (
    t,
  ) async {
    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    expect(find.text('Alpha post'), findsOneWidget);
    expect(find.text('Beta story'), findsOneWidget);
    expect(find.text('Educator — Asha'), findsOneWidget);
    await t.tap(find.text('Pending').first);
    await _run(t);
    expect(server.calls.any((c) => c.$3['status'] == 'pending_review'), isTrue);
    expect(find.text('Alpha post'), findsNothing);
    await done(t);
  });

  testWidgets('Add shows only with the permission', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const BlogPostsScreen(), user);
    expect(find.byTooltip('Add blog post'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    expect(find.byTooltip('Add blog post'), findsOneWidget);
    await done(t);
  });

  testWidgets('add: checked first, then sent as the website wants', (t) async {
    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    await t.tap(find.byTooltip('Add blog post'));
    await _run(t, 500);
    await t.tap(find.text('Save blog post'));
    await _run(t, 300);
    expect(find.text('Please enter a title.'), findsOneWidget);
    await t.enterText(field('Title'), 'New post');
    await t.enterText(field('Slug (optional)'), 'Bad Slug');
    await t.tap(find.text('Save blog post'));
    await _run(t, 300);
    expect(
      find.text(
        'Slug may only contain lowercase letters, numbers, and hyphens.',
      ),
      findsOneWidget,
    );
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await t.enterText(field('Slug (optional)'), 'new-post');
    await t.ensureVisible(find.text('Add paragraph').first);
    await t.tap(find.text('Add paragraph').first);
    await _run(t, 300);
    await t.enterText(field('Paragraph 1'), 'Hello there');
    await t.tap(find.text('Save blog post'));
    await _run(t);
    final f = _fields(server.lastBody);
    expect(f['title'], 'New post');
    expect(f['slug'], 'new-post');
    expect(f['category'], 'Insights');
    expect(f['status'], 'draft');
    expect(jsonDecode(f['lead_json']!), ['Hello there']);
    expect(jsonDecode(f['tags_json']!), isEmpty);
    await done(t);
  });

  testWidgets('edit starts from the saved post; delete asks first', (t) async {
    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    await t.tap(find.text('Alpha post'));
    await _run(t, 600);
    expect(find.text('Edit blog post'), findsOneWidget);
    await t.enterText(field('Title'), 'Alpha post 2');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final f = _fields(server.lastBody);
    expect(f['title'], 'Alpha post 2');
    expect(f['slug'], 'slug-1');
    expect(f['read_minutes'], '4');
    expect(jsonDecode(f['lead_json']!), [
      'First paragraph',
      'Second paragraph',
    ]);
    expect(jsonDecode(f['tags_json']!), ['one', 'two']);
    expect(jsonDecode(f['close_json']!), ['Bye']);
    await done(t);

    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    await t.tap(find.text('Alpha post'));
    await _run(t, 600);
    await t.ensureVisible(find.text('Delete blog post'));
    await t.tap(find.text('Delete blog post'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('a pending post: Approve asks first, Reject needs a reason', (
    t,
  ) async {
    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    await t.tap(find.text('Beta story'));
    await _run(t, 600);
    await t.tap(find.text('Approve'));
    await _run(t, 400);
    expect(
      server.calls.any((c) => c.$2 == '/console/blog-posts/2/approve'),
      isFalse,
    );
    await t.tap(find.text('Approve').last);
    await _run(t);
    expect(
      server.calls.any((c) => c.$2 == '/console/blog-posts/2/approve'),
      isTrue,
    );
    await done(t);

    server = _Server();
    await show(t, const BlogPostsScreen(), user);
    await t.tap(find.text('Beta story'));
    await _run(t, 600);
    await t.tap(find.text('Reject'));
    await _run(t, 400);
    await t.tap(find.text('Reject').last);
    await _run(t, 400);
    expect(
      server.calls.any((c) => c.$2 == '/console/blog-posts/2/reject'),
      isFalse,
    );
    await t.enterText(find.byType(TextField).last, 'Too short');
    await t.tap(find.text('Reject').last);
    await _run(t);
    expect((server.lastBody as Map)['reason'], 'Too short');
    await done(t);
  });

  testWidgets(
    'a role without approve/reject sees neither; a published post has none',
    (t) async {
      server = _Server()
        ..canApprove = false
        ..canReject = false;
      await show(t, const BlogPostsScreen(), user);
      await t.tap(find.text('Beta story'));
      await _run(t, 600);
      expect(find.text('Approve'), findsNothing);
      expect(find.text('Reject'), findsNothing);
      await done(t);
      server = _Server();
      await show(t, const BlogPostsScreen(), user);
      await t.tap(find.text('Alpha post'));
      await _run(t, 600);
      expect(find.text('Approve'), findsNothing);
      await done(t);
    },
  );

  testWidgets(
    'a role that may only approve sees the post read-only with Approve',
    (t) async {
      server = _Server()
        ..canEdit = false
        ..canDelete = false
        ..canReject = false;
      await show(t, const BlogPostsScreen(), user);
      await t.tap(find.text('Beta story'));
      await _run(t, 600);
      expect(find.text('Save changes'), findsNothing);
      expect(find.text('Delete blog post'), findsNothing);
      expect(find.text('Reject'), findsNothing);
      expect(find.text('Approve'), findsOneWidget);
      await done(t);
    },
  );
}
