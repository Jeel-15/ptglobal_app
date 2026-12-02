import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';

void main() {
  test(
    'reading material id is taken from the web link (dashboard has none)',
    () {
      final j = Journey.fromJson({
        'levels': [
          {
            'reading_materials': [
              {
                'title': 'QUIZ BANK',
                'href':
                    'https://beta.example.com/contests/slava-2026/reading/12',
                'locked': false,
              },
              {'title': 'Locked one', 'href': null, 'locked': true},
              {'id': 7, 'title': 'Has id'},
            ],
          },
        ],
      });
      expect(j.levels.single.materials.map((m) => m['id']), [12, null, 7]);
    },
  );
}
