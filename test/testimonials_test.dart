// The admin console's Testimonials page on the phone: the list and filter, the two card kinds,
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
import 'package:ptglobal_app/features/staff/testimonials/testimonial_form_screen.dart';
import 'package:ptglobal_app/features/staff/testimonials/testimonials_data.dart';
import 'package:ptglobal_app/features/staff/testimonials/testimonials_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canEdit = true;
  Object? lastBody;
  int? failStatus;

  Map<String, dynamic> quote() => {
    'id': 1,
    'kind': 'quote',
    'title': 'Asha Shah',
    'name': 'Asha Shah',
    'role': 'Parent',
    'description': 'Very helpful.',
    'rating': 4.5,
    'sort_order': 2,
    'published': true,
    'image_url': null,
    'has_image': false,
    'video_url': null,
    'media_title': null,
  };

  Map<String, dynamic> media() => {
    'id': 2,
    'kind': 'media',
    'title': 'Clip one',
    'role': null,
    'rating': null,
    'name': null,
    'description': null,
    'sort_order': 0,
    'published': false,
    'image_url': null,
    'has_image': false,
    'video_url': 'https://x.test/v',
    'media_title': 'Clip one',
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
    if (o.path == '/console/testimonials' && o.method == 'GET') {
      final kind = o.queryParameters['kind'];
      data = {
        'counts': {'all': 2, 'quote': 1, 'media': 1},
        'can': {'add': canEdit, 'edit': canEdit, 'delete': canEdit},
        'testimonials': [
          if (kind != 'media') quote(),
          if (kind != 'quote') media(),
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    } else if (o.path.startsWith('/console/testimonials') &&
        o.method != 'GET') {
      lastBody = o.data;
      if (failStatus != null) {
        status = failStatus!;
        errors = {
          'rating': ['The rating field must be between 1 and 5.'],
        };
        message = 'Check the form.';
      } else {
        message = o.method == 'DELETE' ? 'Testimonial deleted.' : 'Saved.';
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
    permissions: {'testimonial.view'},
  );

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Testimonials show only for testimonial.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Testimonials']);
  });

  testWidgets('the list shows both kinds and the Media filter narrows it', (
    t,
  ) async {
    server = _Server();
    await show(t, const TestimonialsScreen(), user);
    expect(find.text('Asha Shah'), findsOneWidget);
    expect(find.text('Clip one'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    await t.ensureVisible(find.text('Image / video'));
    await t.tap(find.text('Image / video'));
    await _run(t);
    expect(find.text('Asha Shah'), findsNothing);
    expect(find.text('Clip one'), findsOneWidget);
    expect(server.calls.any((c) => c.$3['kind'] == 'media'), isTrue);
    await done(t);
  });

  testWidgets('add shows only for testimonial.add', (t) async {
    server = _Server()..canEdit = false;
    await show(t, const TestimonialsScreen(), user);
    expect(find.byTooltip('Add testimonial'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const TestimonialsScreen(), user);
    expect(find.byTooltip('Add testimonial'), findsOneWidget);
    await done(t);
  });

  testWidgets('a quote needs a rating from 1 to 5 before the server is asked', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const TestimonialFormScreen(can: TestimonialCan(add: true)),
      user,
    );
    await t.enterText(field('Name'), 'Ravi');
    await t.enterText(field('Role'), 'Teacher');
    await t.enterText(field('Testimonial'), 'Good');
    await t.enterText(field('Rating (1 to 5)'), '7');
    await _run(t, 300);
    await t.tap(find.text('Save testimonial'));
    await _run(t, 400);
    expect(find.text('Rating must be from 1 to 5.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets('a quote saves its own fields only', (t) async {
    server = _Server();
    await show(
      t,
      const TestimonialFormScreen(can: TestimonialCan(add: true)),
      user,
    );
    await t.enterText(field('Name'), 'Ravi');
    await t.enterText(field('Role'), 'Teacher');
    await t.enterText(field('Testimonial'), 'Good');
    await t.enterText(field('Rating (1 to 5)'), '4');
    await _run(t, 300);
    await t.tap(find.text('Save testimonial'));
    await _run(t);
    final f = {
      for (final e in (server.lastBody as FormData).fields) e.key: e.value,
    };
    expect(f['kind'], 'quote');
    expect(f['name'], 'Ravi');
    expect(f['rating'], '4');
    expect(f['is_published'], '1');
    expect(f.containsKey('video_url'), isFalse);
    await done(t);
  });

  testWidgets('an image / video card needs a picture when added', (t) async {
    server = _Server();
    await show(
      t,
      const TestimonialFormScreen(can: TestimonialCan(add: true)),
      user,
    );
    await t.tap(find.text('Quote card'));
    await _run(t, 400);
    await t.tap(find.text('Image / video card').last);
    await _run(t, 400);
    expect(find.text('Video link (optional)'), findsOneWidget);
    expect(find.text('Rating (1 to 5)'), findsNothing);
    await t.tap(find.text('Save testimonial'));
    await _run(t, 400);
    expect(find.text('Please choose a picture.'), findsOneWidget);
    await done(t);
  });

  testWidgets('the server\'s message shows when it refuses', (t) async {
    server = _Server()..failStatus = 422;
    await show(
      t,
      TestimonialFormScreen(
        testimonial: _Server().quote(),
        can: const TestimonialCan(edit: true),
      ),
      user,
    );
    await t.enterText(field('Name'), 'Asha S');
    await _run(t, 300);
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(
      find.text('The rating field must be between 1 and 5.'),
      findsWidgets,
    );
    await done(t);
  });

  testWidgets('a role that may not edit sees it read-only, delete asks first', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      TestimonialFormScreen(
        testimonial: _Server().quote(),
        can: const TestimonialCan(),
      ),
      user,
    );
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete testimonial'), findsNothing);
    await done(t);
    await show(
      t,
      TestimonialFormScreen(
        testimonial: _Server().quote(),
        can: const TestimonialCan(edit: true, delete: true),
      ),
      user,
    );
    await t.ensureVisible(find.text('Delete testimonial'));
    await t.tap(find.text('Delete testimonial'));
    await _run(t, 400);
    expect(find.text('Delete this testimonial?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await done(t);
  });
}
