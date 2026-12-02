import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/config/env.dart';
import 'package:ptglobal_app/core/util/json.dart';
import 'package:ptglobal_app/features/contests/data/contest_models.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';

void main() {
  test('Env.media re-points local hosts, keeps public URLs', () {
    expect(
      Env.media('http://127.0.0.1:8000/a/b.png'),
      isNot(contains('127.0.0.1')),
    );
    expect(
      Env.media('https://cdn.example.com/x.png'),
      'https://cdn.example.com/x.png',
    );
    expect(Env.media(null), isNull);
  });

  test('json helpers tolerate Laravel quirks', () {
    expect(asInt('12'), 12);
    expect(asInt(null), isNull);
    expect(asBool(1), isTrue);
    expect(asStr(''), isNull);
    expect(asMapList('nope'), isEmpty);
  });

  test('ContestSummary parses list + dashboard shapes', () {
    final c = ContestSummary.fromJson({
      'id': '3',
      'uuid': 'u',
      'slug': 's',
      'name': 'N',
      'days_left': 22,
      'registration_open': true,
      'fee_type': 'free',
    });
    expect(c.id, 3);
    expect(c.isFree, isTrue);
    final d = ContestSummary.fromJson({'id': 1, 'when': 'Register by X'});
    expect(d.registerBy, 'Register by X');
    expect(d.uuid, isNull);
  });

  test('Dashboard parses with missing sections', () {
    final d = Dashboard.fromData({
      'completion': {
        'percent': 50,
        'label': 'Medium',
        'items': {'Gender': false, 'Address': true},
      },
      'dashboard': {
        'stats': [
          {'label': 'Contests', 'value': 2, 'icon': 'emoji_events'},
        ],
      },
    });
    expect(d.missing, ['Gender']);
    expect(d.stats.single.value, 2);
    expect(d.upcoming, isEmpty);
  });
}
