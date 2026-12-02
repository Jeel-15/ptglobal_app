// Events: the list, every button state the website has, free and paid joins.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/events/event_detail_screen.dart';
import 'package:ptglobal_app/features/events/events_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  _Server({this.event = const {}, this.events});
  Map<String, dynamic> event;
  final List<Map<String, dynamic>>? events;
  final calls = <String>[];
  final queries = <String>[];

  Map<String, dynamic> get _card => {
    'uuid': 'e1',
    'title': 'Science Meet',
    'excerpt': 'A day of talks',
    'starts_at': '2027-01-05T10:00:00+05:30',
    'ends_at': '2027-01-05T13:00:00+05:30',
    'venue': 'Ahmedabad',
    'fee_label': 'INR 150.00',
    'fee_type': 'paid',
    'spots_left': 4,
    'status': 'open',
    ...event,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add('${o.method} ${o.uri.path.replaceFirst('/api/v1', '')}');
    queries.add(o.uri.query);
    Object data;
    if (o.path == '/events') {
      data = {
        'events': events ?? [_card],
      };
    } else if (o.path.endsWith('/register')) {
      data = {'needs_payment': true};
    } else if (o.path.endsWith('/pay')) {
      data = {
        'payment': {'uuid': 'p1', 'paid': true},
      };
    } else {
      data = {
        ..._card,
        'overview_html': 'Talks and a quiz.',
        'highlights': ['Live demos'],
        'attend_for': ['Class 8 and up'],
        'fee': {
          'gateways': [
            {'code': 'razorpay'},
          ],
        },
      };
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'Payment successful.',
        'data': data,
        'meta': {'last_page': 1},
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

Future<void> _show(WidgetTester tester, _Server server, Widget home) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 720);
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
            textScaler: const TextScaler.linear(1.5),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await _run(tester);
}

Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('list shows the event card', (tester) async {
    await _show(tester, _Server(), const EventsScreen());
    expect(find.text('Science Meet'), findsOneWidget);
    expect(find.text('INR 150.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('Upcoming first, month heading, Past asks the server', (
    tester,
  ) async {
    final server = _Server(
      events: [
        {..._Server().event, 'uuid': 'e1', 'title': 'First Meet'},
        {
          'uuid': 'e2',
          'title': 'Second Meet',
          'starts_at': '2027-02-03T10:00:00+05:30',
          'fee_label': 'Free',
        },
      ],
    );
    await _show(tester, server, const EventsScreen());
    expect(server.queries.first, contains('when=upcoming'));
    expect(find.text('First Meet'), findsOneWidget); // the big card
    expect(find.text('Second Meet'), findsOneWidget);
    expect(find.text('February 2027'), findsOneWidget);
    await tester.tap(find.text('Past'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(server.queries.last, contains('when=past'));
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('empty list says so', (tester) async {
    await _show(tester, _Server(events: []), const EventsScreen());
    expect(find.text('No upcoming events'), findsOneWidget);
    await _done(tester);
  });

  for (final (state, label) in [
    (<String, dynamic>{'status': 'full'}, 'EVENT FULL'),
    (<String, dynamic>{'status': 'closed'}, 'REGISTRATION CLOSED'),
    (<String, dynamic>{'can_register': true}, 'REGISTER · INR 150.00'),
    (
      <String, dynamic>{
        'registration': {
          'status': 'pending_payment',
          'payment_status': 'pending',
        },
      },
      'COMPLETE PAYMENT · INR 150.00',
    ),
    (
      <String, dynamic>{
        'registration': {
          'status': 'registered',
          'payment_status': 'paid',
          'has_certificate': true,
        },
        'online_url': 'https://meet.example/x',
      },
      'DOWNLOAD CERTIFICATE',
    ),
  ]) {
    testWidgets('button state: $label', (tester) async {
      await _show(
        tester,
        _Server(event: state),
        const EventDetailScreen(uuid: 'e1'),
      );
      expect(find.text(label), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _done(tester);
    });
  }

  testWidgets('paid event: register, pay, celebrate', (tester) async {
    final server = _Server(event: {'can_register': true});
    await _show(tester, server, const EventDetailScreen(uuid: 'e1'));
    await tester.tap(find.text('REGISTER · INR 150.00'));
    await _run(tester);
    expect(
      server.calls,
      containsAllInOrder(['POST /events/e1/register', 'POST /events/e1/pay']),
    );
    expect(find.text("You're in!"), findsOneWidget);
    await _done(tester);
  });

  test('countdown words', () {
    final now = DateTime(2027, 1, 1, 10);
    expect(startsIn(DateTime(2027, 1, 4, 11), now), 'Starts in 3 days');
    expect(startsIn(DateTime(2027, 1, 1, 11), now), 'Starts in 1 hour');
    expect(startsIn(DateTime(2026, 12, 31), now), isNull);
  });
}
