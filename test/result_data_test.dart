import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/results/results_repository.dart';

void main() {
  test(
    'result keeps time_taken_seconds (used to detect auto-submitted attempts)',
    () {
      final r = ResultData.fromData({
        'results_published': false,
        'attempt': {
          'level_name': 'Level 1',
          'time_label': '00:50:00',
          'time_taken_seconds': 3000,
        },
      });
      expect(r.timeTakenSeconds, 3000);
    },
  );
}
