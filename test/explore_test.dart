// Explore: contests first, rows below, empty or missing sections hidden.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/explore/explore_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  _Server({this.full = true});

  /// False is an older server: only the dashboard answers.
  final bool full;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    Map<String, dynamic> contest(int id, bool registered) => {
      'id': id,
      'uuid': 'c$id',
      'slug': 'c$id',
      'name': 'A rather long contest name number $id for a small phone',
      'type': 'Quiz',
      'when': 'Register by 31 Dec 2026',
      'action_label': 'Participate',
      'registered': registered,
    };
    final Object? data = switch (o.path) {
      '/dashboard' => {
        'dashboard': {
          'matched': [contest(1, true), contest(2, false), contest(3, false)],
        },
      },
      _ when !full => null,
      '/events' => {
        'events': [
          {
            'uuid': 'e1',
            'title': 'Science Workshop',
            'starts_at': '2027-01-10T14:00:00+05:30',
            'venue': 'Ahmedabad',
            'fee_label': 'INR 150.00',
          },
        ],
      },
      '/assessments' => {
        'assessments': [
          {'uuid': 'a1'},
        ],
      },
      '/gallery' => {
        'entries': [
          {'uuid': 'g1', 'title': 'Colours', 'student': 'Asha'},
        ],
      },
      '/books' => {
        'books': [
          {'slug': 'b1', 'title': 'Maths Made Easy', 'fee_label': 'Free'},
        ],
      },
      '/blog' => {
        'articles': [
          {'slug': 'x', 'title': 'Weekly quiz', 'author': 'Teacher'},
        ],
      },
      '/cart' => {'count': 2},
      _ => <String, Object>{},
    };
    return ResponseBody.fromString(
      jsonEncode({
        'success': data != null,
        'message': data == null ? 'Not found' : 'ok',
        'data': data,
      }),
      data == null ? 404 : 200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _show(WidgetTester tester, _Server server) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 640);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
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
      child: MaterialApp(
        theme: buildPtgTheme(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(
            textScaler: const TextScaler.linear(1.4),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: const Scaffold(body: ExploreTab()),
      ),
    ),
  );
  await _run(tester);
}

Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _scrollThrough(WidgetTester tester, List<String> expected) async {
  final found = <String>{};
  final list = find.byType(Scrollable).first;
  for (var i = 0; i < 24; i++) {
    for (final t in expected) {
      if (find.text(t).evaluate().isNotEmpty) found.add(t);
    }
    await tester.drag(list, const Offset(0, -240));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  }
  expect(found, expected.toSet());
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('every section, on a small phone with large text', (
    tester,
  ) async {
    await _show(tester, _Server());
    // The featured contest is one the student has not joined yet.
    expect(find.textContaining('number 2'), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // cart badge
    await _scrollThrough(tester, [
      'Contests for you',
      'Events',
      'Test yourself',
      'Art by students',
      'Books',
      'Educator Speaks',
    ]);
    await _done(tester);
  });

  testWidgets('sections the server does not have stay hidden', (tester) async {
    await _show(tester, _Server(full: false));
    await _scrollThrough(tester, ['Contests for you']);
    for (final t in ['Events', 'Books', 'Test yourself', 'Educator Speaks']) {
      expect(find.text(t), findsNothing);
    }
    await _done(tester);
  });
}
