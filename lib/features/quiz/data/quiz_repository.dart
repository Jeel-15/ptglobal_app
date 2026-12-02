import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import 'quiz_models.dart';

/// S5 - Quiz (start / play / answer / submit).
class QuizRepository {
  QuizRepository(this._api);
  final ApiClient _api;

  Future<StartResult> start(String contestUuid, int levelId) async {
    final r = await _api.post('/contests/$contestUuid/levels/$levelId/start');
    return _parse(r);
  }

  Future<StartResult> play(String contestUuid, String attemptUuid) async {
    final r = await _api.get(
      '/contests/$contestUuid/attempts/$attemptUuid/play',
    );
    return _parse(r);
  }

  StartResult _parse(ApiEnvelope r) {
    final attempt = asMap(r.data['attempt']);
    final submitted = asBool(r.data['submitted']);
    final play = r.data['play'];
    return StartResult(
      submitted: submitted,
      attemptUuid: asStr(attempt['uuid']),
      message: r.message,
      session: (!submitted && play is Map)
          ? QuizSession.fromPlay(
              Map<String, dynamic>.from(play),
              asStr(attempt['level_name']) ?? 'Quiz',
            )
          : null,
    );
  }

  /// Returns remaining seconds from the server (clock sync) or null when the
  /// attempt was already submitted (409).
  Future<({int? remaining, bool submitted})> answer(
    String contestUuid,
    String attemptUuid,
    QuizQuestion q,
  ) async {
    final r = await _api.post(
      '/contests/$contestUuid/attempts/$attemptUuid/answer',
      body: {
        'question_id': q.id,
        'option_ids': q.selected,
        'response': q.response.isEmpty ? null : q.response,
      },
    );
    return (
      remaining: asInt(r.data['remaining_seconds']),
      submitted: asBool(r.data['submitted']),
    );
  }

  /// Consumes one listen of an audio passage and returns a short-lived signed
  /// URL the player can open without the Bearer token.
  Future<({String url, int used, int? limit})> listen(
    String contestUuid,
    String attemptUuid,
    int passageId,
  ) async {
    final r = await _api.post(
      '/contests/$contestUuid/attempts/$attemptUuid/passages/$passageId/listen',
    );
    return (
      url: asStr(r.data['audio_url']) ?? '',
      used: asInt(r.data['listens_used']) ?? 0,
      limit: asInt(r.data['listen_limit']),
    );
  }

  Future<AttemptResult> submit(String contestUuid, String attemptUuid) async {
    final r = await _api.post(
      '/contests/$contestUuid/attempts/$attemptUuid/submit',
    );
    return AttemptResult.fromData(r.data, r.message);
  }
}

final quizRepoProvider = Provider<QuizRepository>(
  (ref) => QuizRepository(ref.watch(apiProvider)),
);
