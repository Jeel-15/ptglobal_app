import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';

Map<String, dynamic> _journey(
  int id, {
  required int done,
  required int total,
  required String state,
  required String status,
}) => {
  'registration_id': id,
  'contest_name': 'C$id',
  'headline': 'Start Level 1',
  'progress_label': 'Ready',
  'cta_label': 'Start Level 1',
  'done_count': done,
  'total_levels': total,
  'levels': [
    {
      'index': 1,
      'level_id': 1,
      'name': 'Level 1',
      'state': state,
      'status': status,
    },
  ],
};

Map<String, dynamic> _action(int id) => {
  'key': 'journey-$id',
  'title': 'Start Level 1',
  'detail': 'x',
};

void main() {
  final d = Dashboard.fromData({
    'dashboard': {
      'journeys': [
        _journey(1, done: 1, total: 1, state: 'is-passed', status: 'Passed'),
        _journey(
          2,
          done: 0,
          total: 2,
          state: 'is-open',
          status: 'Retry available',
        ),
        _journey(3, done: 0, total: 1, state: 'is-open', status: 'Ready'),
      ],
      'next_actions': [_action(1), _action(2), _action(3)],
    },
  });

  test('a passed contest is not offered as "Start Level 1"', () {
    expect(d.actions.map((a) => a.key), ['journey-2', 'journey-3']);
    expect(d.journeys[0].progressLabel, 'All levels passed');
    expect(d.journeys[0].ctaLabel, 'View contest');
  });

  test('a failed attempt says Retry, a fresh level still says Start', () {
    expect(d.actions.map((a) => a.title), ['Retry Level 1', 'Start Level 1']);
    expect(d.journeys[1].progressLabel, 'Retry available');
    expect(d.journeys[2].progressLabel, 'Ready');
  });
}
