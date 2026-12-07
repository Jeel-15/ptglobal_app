import 'dart:async';
// The edit-profile dropdowns ask for the same lists as the website's form.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/profile/edit_profile_screen.dart';
import 'package:ptglobal_app/features/profile/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final asked = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    asked.add(o.uri);
    // The college has no programmes listed; the common list does.
    final empty =
        o.path.endsWith('degree-levels') &&
        o.uri.queryParameters.containsKey('college_id');
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'ok',
        'data': {
          'results': [
            if (!empty) {'id': 9, 'text': 'Listed choice'},
          ],
        },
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

ProfileData _data(String track, {bool needsOnboarding = false}) =>
    ProfileData.fromData({
      'user': {
        'id': 1,
        'name': 'Asha',
        'email': 'a@example.test',
        'needs_onboarding': needsOnboarding,
      },
      'student': {
        'track': track,
        'country_id': 1,
        'country': {'name': 'India'},
        'board_id': 2,
        'board': {'name': 'CBSE'},
        'college_id': 3,
        'college': {'name': 'Some College'},
      },
      'completion': {'percent': 0, 'items': <String, dynamic>{}},
    });

Future<_Server> _open(
  WidgetTester tester,
  ProfileData data,
  String field,
) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final server = _Server();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 1800);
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
        home: EditProfileScreen(data: data),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  // The label sits just above its box.
  await tester.tapAt(
    tester.getBottomLeft(find.text(field)) + const Offset(40, 30),
  );
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text('Listed choice'), findsOneWidget);
  return server;
}

Future<void> _show(WidgetTester tester, ProfileData data) async {
  final key = GlobalKey<NavigatorState>();
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 1800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        apiProvider.overrideWithValue(
          ApiClient(
            readToken: () => 't',
            dio: Dio(BaseOptions(baseUrl: 'http://x/api/v1'))
              ..httpClientAdapter = _Server(),
          ),
        ),
      ],
      child: MaterialApp(
        theme: buildPtgTheme(),
        navigatorKey: key,
        home: const SizedBox(),
      ),
    ),
  );
  unawaited(
    key.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => EditProfileScreen(data: data)),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('going back with nothing changed does not ask', (tester) async {
    await _show(tester, _data('school'));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Discard changes?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('going back after a change asks before discarding', (
    tester,
  ) async {
    await _show(tester, _data('school'));
    await tester.enterText(find.byType(EditableText).first, 'Someone New');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Discard changes?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('profile form lists every school', (tester) async {
    final server = await _open(tester, _data('school'), 'School');
    expect(server.asked.single.path, endsWith('/masters/schools'));
    expect(server.asked.single.queryParameters, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('finishing sign-up narrows schools to the board', (tester) async {
    final server = await _open(
      tester,
      _data('school', needsOnboarding: true),
      'School',
    );
    expect(server.asked.single.queryParameters, {'board_id': '2'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('profile form offers every medium', (tester) async {
    final server = await _open(tester, _data('school'), 'Medium');
    expect(server.asked.single.queryParameters, {'common': '1'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('profile form lists grades by board only', (tester) async {
    final server = await _open(tester, _data('school'), 'Class / Grade');
    expect(server.asked.single.queryParameters, {'board_id': '2'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('empty degree levels fall back to the common list', (
    tester,
  ) async {
    final server = await _open(tester, _data('college'), 'Degree level');
    expect(server.asked.map((u) => u.queryParameters), [
      {'college_id': '3'},
      {'common': '1', 'country_id': '1'},
    ]);
    await tester.pumpWidget(const SizedBox());
  });
}
