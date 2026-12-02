import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/contests/data/contest_extras.dart';
import 'package:ptglobal_app/features/contests/data/contest_models.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';
import 'package:ptglobal_app/features/quiz/data/quiz_models.dart';

Map<String, dynamic> _data(String file) =>
    (jsonDecode(File('test/fixtures/$file').readAsStringSync())
            as Map<String, dynamic>)['data']
        as Map<String, dynamic>;

/// Contract tests: real responses captured from the Laravel API
/// (docs/mobile-app/03 + 10). If the backend renames a field these fail
/// before the app breaks on a phone.
void main() {
  group('GET /contests/{uuid}', () {
    final d = ContestDetail.fromData(_data('contest_detail.json'));

    test('core + levels', () {
      expect(d.summary.uuid, isNotNull);
      expect(d.levels.single.questionsCount, 5);
      expect(d.levels.single.maxAttempts, 1);
      expect(d.levels.single.state, 'is-open');
      expect(d.levels.single.attemptUuid, isNotNull);
    });

    test('promo video, partners, includes', () {
      final x = d.extras;
      expect(x.video?.youtubeId, '_xmXFTA2MJg');
      expect(x.video?.poster, contains('youtube'));
      expect(x.partners.map((p) => p.role), [
        'organiser',
        'collaboration',
        'supporter',
      ]);
      expect(x.partners.first.roleLabel, 'Organiser');
      expect(x.levelsLabel, 'L1');
      expect(x.format, isNotNull);
    });

    test('faqs, info + award sections (prose and table), ceremony', () {
      final x = d.extras;
      expect(x.faqs.length, 3);
      expect(x.faqs.first.q, contains('take part'));
      expect(x.infoSections.single.heading, 'Syllabus');
      expect(x.awardSections.length, 2);
      expect(x.awardSections.first.isTable, isFalse);
      expect(x.awardSections.last.isTable, isTrue);
      expect(x.awardSections.last.rows.first, ['1st', 'Trophy + certificate']);
      expect(x.ceremony?.sections.length, 2);
      expect(x.ceremony?.venue, contains('Ahmedabad'));
    });

    test(
      'null image urls do not crash (backend returns null, not a default)',
      () {
        expect(d.banner, isNull);
        expect(d.summary.imageUrl, isNull);
      },
    );
  });

  group('parsing is tolerant', () {
    test('missing / wrong-typed sections fall back to empty', () {
      final x = ContestExtras.fromData({
        'contest': {'promo_video': 'oops'},
        'faqs': 'x',
        'award_sections': [
          {'heading': 'H', 'columns': null, 'rows': 5},
        ],
        'partners': [
          {'name': ''},
        ],
        'related': [
          {'name': 'Other', 'slug': 'other', 'uuid': 'u1'},
        ],
        'discover': [
          {'type_label': 'Article', 'title': 'T', 'url': 'http://x/y'},
        ],
        'results_gallery': [
          {'title': 'Art', 'rank': '1'},
        ],
      });
      expect(x.video, isNull);
      expect(x.faqs, isEmpty);
      expect(x.awardSections.single.isTable, isFalse);
      expect(x.partners, isEmpty);
      expect(x.related.single.uuid, 'u1');
      expect(x.discover.single.type, 'Article');
      expect(x.gallery.single.rank, 1);
      expect(ContestExtras.fromData(const {}).faqs, isEmpty);
    });

    test('youtube id derived from url when only url is sent', () {
      final v = PromoVideo.from({
        'url': 'https://www.youtube.com/shorts/abcDEF12345',
      });
      expect(v?.youtubeId, 'abcDEF12345');
    });
  });

  group('GET /dashboard', () {
    final dash = Dashboard.fromData(_data('dashboard.json'));

    test('upcoming rows carry uuid + registration state', () {
      final u = dash.upcoming.first;
      expect(u.uuid, isNotNull);
      expect(u.registered, isTrue);
    });

    test('journey carries contest uuid and level attempt uuid', () {
      final j = dash.journeys.first;
      expect(j.contestUuid, isNotNull);
      expect(j.levels.first.attemptUuid, isNotNull);
      expect(j.levels.first.current, isTrue); // is-open
    });
  });

  group('quiz passages', () {
    test('audio passage limits parsed', () {
      final s = QuizSession.fromPlay({
        'attempt_uuid': 'a',
        'remaining_seconds': 100,
        'questions': [
          {'id': 1, 'type': 'mcq', 'mode': 'options', 'passage_id': 9},
        ],
        'passages': [
          {
            'id': 9,
            'kind': 'audio',
            'body': null,
            'listen_limit': 2,
            'listens_used': 1,
            'question_ids': [1],
          },
        ],
      }, 'Level 1');
      final p = s.passageFor(s.questions.first)!;
      expect(p.isAudio, isTrue);
      expect(p.listenLimit, 2);
      expect(p.listensUsed, 1);
    });

    test('submit response with null score (A.63) parses', () {
      final r = AttemptResult.fromData({
        'attempt': {
          'level_name': 'Level 1',
          'score': null,
          'percent': null,
          'passed': null,
        },
      }, 'ok');
      expect(r.percent, isNull);
      expect(r.passed, isFalse);
    });
  });
}
