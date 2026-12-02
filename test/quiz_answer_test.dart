import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/util/json.dart';
import 'package:ptglobal_app/features/quiz/data/quiz_models.dart';

void main() {
  test('asMap of a non-map (server sends [] for empty answers) is mutable', () {
    final m = asMap(<dynamic>[]);
    m['1'] = 2; // used to throw: unmodifiable const map
    expect(m['1'], 2);
  });

  test('match question counts as answered once a pair is picked', () {
    final q = QuizQuestion.fromJson({
      'id': 1,
      'type': 'match',
      'mode': 'match',
      'statement': 'x',
      'match': {
        'left': [
          {'id': 1, 'text': 'A'},
        ],
        'right': [
          {'id': 1, 'text': 'a'},
        ],
      },
      'response': {'matches': []},
    });
    expect(q.answered, false);
    final m = asMap(q.response['matches']);
    m['1'] = 1;
    q.response['matches'] = m;
    expect(q.answered, true);
  });
}
