import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../quiz/data/quiz_models.dart';
import '../quiz/data/quiz_repository.dart';
import 'assessment_models.dart';

/// `GET /assessments/{uuid}`.
final assessmentProvider = FutureProvider.autoDispose
    .family<AssessmentDetail, String>(
      (ref, uuid) async => AssessmentDetail.fromJson(
        (await ref.watch(apiProvider).get('/assessments/$uuid')).data,
      ),
      retry: (_, _) => null,
    );

final assessmentResultProvider = FutureProvider.autoDispose
    .family<AssessmentResult, ({String assessment, String attempt})>(
      (ref, id) async => AssessmentResult.fromJson(
        (await ref
                .watch(apiProvider)
                .get(
                  '/assessments/${id.assessment}/attempts/${id.attempt}/result',
                ))
            .data,
      ),
      retry: (_, _) => null,
    );

/// The contest quiz player pointed at the assessment endpoints. The website
/// does the same: one player, two sets of URLs.
class AssessmentQuizRepository implements QuizRepository {
  AssessmentQuizRepository(this._client);
  final ApiClient _client;

  /// Time since the last save: the website sends the seconds spent on each
  /// question, and the health report's time score is built from them.
  final _sinceSave = Stopwatch();

  @override
  Future<StartResult> start(String contestUuid, int levelId) async {
    final r = await _client.post('/assessments/$contestUuid/start');
    final attempt = asMap(r.data['attempt']);
    _sinceSave
      ..reset()
      ..start();
    return StartResult(
      submitted: false,
      attemptUuid: asStr(attempt['uuid']),
      message: r.message,
      session: QuizSession.fromPlay(
        asMap(r.data['play']),
        asStr(attempt['level_name']) ?? 'Assessment',
      ),
    );
  }

  /// Starting again resumes the open attempt, so there is no separate play.
  @override
  Future<StartResult> play(String contestUuid, String attemptUuid) =>
      start(contestUuid, 0);

  @override
  Future<({int? remaining, bool submitted})> answer(
    String contestUuid,
    String attemptUuid,
    QuizQuestion q,
  ) async {
    final spent = _sinceSave.elapsed.inSeconds;
    final r = await _client.post(
      '/assessments/$contestUuid/attempts/$attemptUuid/answer',
      body: {
        'question_id': q.id,
        'option_ids': q.selected,
        'response': q.response.isEmpty ? null : q.response,
        'time_spent': spent,
      },
    );
    _sinceSave.reset();
    return (
      remaining: asInt(r.data['remaining_seconds']),
      submitted: asBool(r.data['submitted']),
    );
  }

  /// Assessments have no audio passages.
  @override
  Future<({String url, int used, int? limit})> listen(
    String contestUuid,
    String attemptUuid,
    int passageId,
  ) => throw UnsupportedError('Assessments have no audio passages.');

  @override
  Future<AttemptResult> submit(String contestUuid, String attemptUuid) async {
    final r = await _client.post(
      '/assessments/$contestUuid/attempts/$attemptUuid/submit',
    );
    return AttemptResult.fromData(r.data, r.message);
  }
}
