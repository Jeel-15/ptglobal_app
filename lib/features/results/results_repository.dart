import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';

/// S6 - result, leaderboard, winners. Scores/ranks are null until the
/// organiser publishes results; the UI shows the result date instead.
class ResultData {
  const ResultData({
    required this.published,
    required this.levelName,
    this.resultDate,
    this.message = '',
    this.score,
    this.maxScore,
    this.percent,
    this.passed = false,
    this.timeLabel,
    this.timeTakenSeconds,
    this.passPercent,
    this.ranks = const {},
    this.subjects = const [],
    this.certificateAvailable = false,
  });
  final bool published;
  final String levelName;
  final String? resultDate;
  final String message;
  final double? score;
  final double? maxScore;
  final double? percent;
  final bool passed;
  final String? timeLabel;
  final int? timeTakenSeconds;
  final String? passPercent;
  final Map<String, int> ranks;
  final List<Map<String, dynamic>> subjects;
  final bool certificateAvailable;

  factory ResultData.fromData(Map<String, dynamic> d) {
    final a = asMap(d['attempt']);
    final sc = asMap(d['score']);
    return ResultData(
      published: asBool(d['results_published']),
      levelName: asStr(a['level_name']) ?? 'Level',
      resultDate: asStr(d['result_date']),
      message: asStr(d['message']) ?? '',
      score: asDouble(sc['score']),
      maxScore: asDouble(sc['max_score']),
      percent: asDouble(sc['percent']),
      passed: asBool(sc['passed']),
      timeLabel: asStr(a['time_label']),
      timeTakenSeconds: asInt(a['time_taken_seconds']),
      passPercent: asStr(a['pass_percent']),
      ranks: {
        for (final e in asMap(d['ranks']).entries)
          if (asInt(e.value) != null) e.key: asInt(e.value)!,
      },
      subjects: asMapList(d['subject_scores']),
      certificateAvailable: asBool(asMap(d['certificate'])['available']),
    );
  }
}

class Board {
  const Board({required this.title, required this.rows});
  final String title;
  final List<Map<String, dynamic>> rows;
}

class LeaderboardData {
  const LeaderboardData({
    required this.rows,
    required this.scopes,
    required this.scope,
    required this.levels,
    required this.levelId,
    this.boards = const [],
  });

  /// Upload contests: jury standings, one board per category.
  final List<Board> boards;
  final List<Map<String, dynamic>> rows;
  final Map<String, String> scopes;
  final String scope;
  final List<(int, String)> levels;
  final int? levelId;
}

class ResultsRepository {
  ResultsRepository(this._api);
  final ApiClient _api;

  Future<ResultData> result(String contest, String attempt) async =>
      ResultData.fromData(
        (await _api.get('/contests/$contest/attempts/$attempt/result')).data,
      );

  Future<LeaderboardData> leaderboard(
    String contest, {
    int? levelId,
    String scope = 'national',
  }) async {
    final d = (await _api.get(
      '/contests/$contest/leaderboard',
      query: {'level_id': ?levelId, 'scope': scope},
    )).data;
    return LeaderboardData(
      boards: _boards(d['boards']),
      rows: asMapList(d['rows']),
      scopes: {for (final e in asMap(d['scopes']).entries) e.key: '${e.value}'},
      scope: asStr(d['scope']) ?? scope,
      levels: [
        for (final l in asMapList(d['level_options']))
          if (asInt(l['id']) != null)
            (asInt(l['id'])!, asStr(l['name']) ?? 'Level'),
      ],
      levelId: asInt(asMap(d['level'])['id']),
    );
  }

  static List<Board> _boards(Object? raw) => [
    for (final b in asMapList(raw))
      Board(
        title: asStr(asMap(b['category'])['name']) ?? 'Top performers',
        rows: asMapList(b['rows']),
      ),
  ];

  Future<List<Board>> winners(String contest, {int? levelId}) async {
    final d = (await _api.get(
      '/contests/$contest/winners',
      query: {'level_id': ?levelId},
    )).data;
    return [
      ..._boards(d['boards']),
      if (d['boards'] == null && d['rows'] is List)
        Board(title: 'Top performers', rows: asMapList(d['rows'])),
    ];
  }
}

final resultsRepoProvider = Provider<ResultsRepository>(
  (ref) => ResultsRepository(ref.watch(apiProvider)),
);
