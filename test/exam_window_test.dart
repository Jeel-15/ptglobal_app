import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';

Map<String, dynamic> _level(String state, String? reason) => {
  'state': state,
  'lock_reason': reason,
};

const _beta =
    'This level is not open for your region right now. '
    'Opens 16 Dec 2026 00:00 → 20 Dec 2026 00:00.';

void main() {
  test(
    'before the window: shows the opening date, not "Next level locked"',
    () {
      expect(
        opensLabel([_level('is-locked', _beta)], now: DateTime(2026, 11, 30)),
        'Opens 16 Dec 2026',
      );
    },
  );

  test('after the window: says closed', () {
    expect(
      opensLabel([_level('is-locked', _beta)], now: DateTime(2026, 12, 21)),
      'Contest closed',
    );
  });

  test('playable level or other lock reasons are left alone', () {
    expect(opensLabel([_level('is-open', null)]), isNull);
    expect(
      opensLabel([
        _level('is-locked', 'Locked — finish and pass Level 1 first.'),
      ]),
      isNull,
    );
  });

  test('journey uses it as the status label', () {
    final j = Journey.fromJson({
      'progress_label': 'Next level locked',
      'total_levels': 1,
      'done_count': 0,
      'levels': [_level('is-locked', _beta)],
    });
    expect(
      j.progressLabel,
      anyOf(startsWith('Opens'), equals('Contest closed')),
    );
  });
}
