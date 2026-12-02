import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/pip_refresh.dart';

Widget _host(Future<void> Function() onRefresh, {bool Function()? failed}) =>
    MaterialApp(
      home: Scaffold(
        body: PipRefresh(
          onRefresh: onRefresh,
          failed: failed,
          loadingText: 'Loading now',
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [SizedBox(height: 80, child: Text('row'))],
          ),
        ),
      ),
    );

Future<void> _step(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  Future<void> run(
    WidgetTester tester, {
    required bool fail,
    required String done,
  }) async {
    final gate = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      _host(() {
        calls++;
        return gate.future;
      }, failed: () => fail),
    );
    expect(find.text('Pull to refresh'), findsNothing);

    final g = await tester.startGesture(tester.getCenter(find.text('row')));
    await g.moveBy(const Offset(0, 60));
    await tester.pump();
    await g.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(find.text('Pull to refresh'), findsOneWidget);

    await g.moveBy(const Offset(0, 300));
    await _step(tester, 250);
    expect(find.text('Let go!'), findsOneWidget);

    await g.up();
    await _step(tester, 500);
    expect(find.text('Loading now'), findsOneWidget);
    expect(calls, 1);

    gate.complete();
    await _step(tester, 700); // past the 650 ms minimum
    expect(find.text(done), findsOneWidget);

    await _step(tester, 1600);
    expect(find.text(done), findsNothing);
    expect(tester.takeException(), isNull);
  }

  testWidgets('pull, arm, load, then "All fresh!"', (tester) async {
    await run(tester, fail: false, done: 'All fresh!');
  });

  testWidgets('a failed refresh says so', (tester) async {
    await run(tester, fail: true, done: 'Could not update');
  });
}
