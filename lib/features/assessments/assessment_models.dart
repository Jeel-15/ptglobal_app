import '../../core/util/json.dart';

/// "45" for 45.0, "62.5" for 62.5, as the website prints marks.
String trimNum(Object? v) {
  final n = asDouble(v);
  if (n == null) return '—';
  return n == n.roundToDouble() ? n.round().toString() : n.toString();
}

String _s(Map<String, dynamic> r, String k) => '${r[k] ?? ''}';

/// A row of the assessments list.
class AssessmentItem {
  const AssessmentItem({
    required this.uuid,
    this.type = '',
    this.title = '',
    this.scope,
    this.questions = 0,
    this.duration = '',
  });

  factory AssessmentItem.fromJson(Map<String, dynamic> j) => AssessmentItem(
    uuid: asStr(j['uuid']) ?? '',
    type: asStr(j['type']) ?? '',
    title: asStr(j['title']) ?? '',
    scope: asStr(j['scope']),
    questions: asInt(j['questions']) ?? 0,
    duration: asStr(j['duration']) ?? '',
  );

  final String uuid;
  final String type;
  final String title;
  final String? scope;
  final int questions;
  final String duration;
}

class ReadingMaterial {
  const ReadingMaterial({
    required this.id,
    this.title = '',
    this.kind = '',
    this.externalUrl,
    this.fileName,
  });

  factory ReadingMaterial.fromJson(Map<String, dynamic> j) => ReadingMaterial(
    id: asInt(j['id']) ?? 0,
    title: asStr(j['title']) ?? '',
    kind: asStr(j['kind']) ?? '',
    externalUrl: asStr(j['external_url']),
    fileName: asStr(j['file_name']),
  );

  final int id;
  final String title;
  final String kind;
  final String? externalUrl;
  final String? fileName;
}

/// The score that counts across attempts.
class EffectiveScore {
  const EffectiveScore({
    this.strategy = '',
    this.score,
    this.maxScore,
    this.percent,
    this.attempts = 0,
    this.passed,
  });

  factory EffectiveScore.fromJson(Map<String, dynamic> j) => EffectiveScore(
    strategy: asStr(j['strategy']) ?? '',
    score: j['score'],
    maxScore: j['max_score'],
    percent: j['percent'],
    attempts: asInt(j['attempts']) ?? 0,
    passed: j['passed'] == null ? null : asBool(j['passed']),
  );

  final String strategy;
  final Object? score;
  final Object? maxScore;
  final Object? percent;
  final int attempts;
  final bool? passed;
}

class AttemptRow {
  const AttemptRow({
    required this.uuid,
    this.number = 0,
    this.score,
    this.maxScore,
    this.percent,
    this.passed,
    this.certificateUuid,
    this.submittedAt = '',
    this.timeTaken = '',
  });

  factory AttemptRow.fromJson(Map<String, dynamic> j) => AttemptRow(
    uuid: asStr(j['uuid']) ?? '',
    number: asInt(j['number']) ?? 0,
    score: j['score'],
    maxScore: j['max_score'],
    percent: j['percent'],
    passed: j['passed'] == null ? null : asBool(j['passed']),
    certificateUuid: asStr(j['certificate_uuid']),
    submittedAt: asStr(j['submitted_at']) ?? '',
    timeTaken: asStr(j['time_taken']) ?? '',
  );

  final String uuid;
  final int number;
  final Object? score;
  final Object? maxScore;
  final Object? percent;
  final bool? passed;
  final String? certificateUuid;
  final String submittedAt;
  final String timeTaken;
}

/// The assessment page.
class AssessmentDetail {
  const AssessmentDetail({
    this.type = '',
    this.title = '',
    this.scope = '',
    this.questions = 0,
    this.durationMinutes = 0,
    this.passPercentage,
    this.eligible = false,
    this.notEligibleReason = '',
    this.instructions,
    this.hasOpenAttempt = false,
    this.openAttemptTimed = false,
    this.effective,
    this.history = const [],
    this.materials = const [],
  });

  factory AssessmentDetail.fromJson(Map<String, dynamic> j) {
    final open = asMap(j['open_attempt']);
    final eff = asMap(j['effective']);
    return AssessmentDetail(
      type: asStr(j['type']) ?? '',
      title: asStr(j['title']) ?? '',
      scope: asStr(j['scope']) ?? '',
      questions: asInt(j['questions']) ?? 0,
      durationMinutes: asInt(j['duration_minutes']) ?? 0,
      passPercentage: asDouble(j['pass_percentage']),
      eligible: asBool(j['eligible']),
      notEligibleReason: asStr(j['not_eligible_reason']) ?? '',
      instructions: asStr(j['instructions']),
      hasOpenAttempt: open.isNotEmpty,
      openAttemptTimed: asBool(open['timed']),
      effective: eff.isEmpty ? null : EffectiveScore.fromJson(eff),
      history: [
        for (final a in asMapList(j['history'])) AttemptRow.fromJson(a),
      ],
      materials: [
        for (final m in asMapList(j['materials'])) ReadingMaterial.fromJson(m),
      ],
    );
  }

  final String type;
  final String title;
  final String scope;
  final int questions;
  final int durationMinutes;
  final double? passPercentage;
  final bool eligible;
  final String notEligibleReason;
  final String? instructions;
  final bool hasOpenAttempt;
  final bool openAttemptTimed;
  final EffectiveScore? effective;
  final List<AttemptRow> history;
  final List<ReadingMaterial> materials;

  /// Start, Resume or Try again.
  String get startLabel => hasOpenAttempt
      ? 'Resume'
      : history.isEmpty
      ? 'Start assessment'
      : 'Try again';
}

/// A titled list of label / value rows in the health report.
class HealthTable {
  const HealthTable(this.title, this.rows);
  final String title;
  final List<(String, String)> rows;
}

class TrendPoint {
  const TrendPoint(this.label, this.value, this.current);
  final String label;
  final String value;
  final bool current;
}

class NextAssessment {
  const NextAssessment(this.uuid, this.title, this.type);
  final String uuid;
  final String title;
  final String? type;
}

/// The academic health report of one attempt, ready to show.
class HealthReport {
  const HealthReport({
    required this.summary,
    this.tables = const [],
    this.timeText,
    this.trend = const [],
    this.gaps = const [],
    this.next,
  });

  /// `null` when the assessment has no report.
  static HealthReport? fromJson(Map<String, dynamic> h) {
    if (h.isEmpty) return null;
    List<(String, String)> rows(
      String key,
      (String, String) Function(Map<String, dynamic>) row,
    ) => [for (final r in asMapList(h[key])) row(r)];

    final tables = <HealthTable>[];
    void add(String title, List<(String, String)> r) {
      if (r.isNotEmpty) tables.add(HealthTable(title, r));
    }

    add(
      'Dimensions (weight · score · weighted)',
      rows(
        'dimensions',
        (r) => (
          _s(r, 'label'),
          '${_s(r, 'weight_label')} · ${_s(r, 'raw_label')} · ${_s(r, 'weighted_label')}',
        ),
      ),
    );
    add(
      'Chapters',
      rows(
        'chapters',
        (r) => (_s(r, 'name'), '${_s(r, 'accuracy_label')} · ${_s(r, 'band')}'),
      ),
    );
    add(
      'Topics',
      rows(
        'topics',
        (r) => (
          _s(r, 'name'),
          '${_s(r, 'stars')} / ${r['star_flags'] is List ? (r['star_flags'] as List).length : 0} stars (${_s(r, 'accuracy_label')})',
        ),
      ),
    );
    add(
      'Bloom levels',
      rows(
        'blooms',
        (r) => (
          _s(r, 'name'),
          '${_s(r, 'accuracy_label')} (${_s(r, 'attempted')} answered)',
        ),
      ),
    );
    add(
      'Difficulty',
      rows('difficulties', (r) => (_s(r, 'name'), _s(r, 'accuracy_label'))),
    );

    final time = asMap(h['time']);
    final timeText = (asInt(time['scored']) ?? 0) > 0
        ? 'Average ${_s(time, 'avg_spent')}s against ${_s(time, 'avg_suggested')}s suggested. '
              'Time score ${_s(time, 'score_label')}.'
        : null;

    add(
      'Comparison (average health)',
      rows(
        'comparisons',
        (r) => (
          _s(r, 'label'),
          '${_s(r, 'average_label')} (${_s(r, 'students')} students)',
        ),
      ),
    );
    add(
      'Subject-wise (average · best · health)',
      rows(
        'subjects',
        (r) => (
          '${_s(r, 'subject')} (${_s(r, 'assessments')})',
          '${_s(r, 'average_label')} · ${_s(r, 'best_label')} · ${_s(r, 'health_label')}',
        ),
      ),
    );

    final trend = asMapList(h['trend']);
    final next = asMap(h['next']);
    return HealthReport(
      summary: [
        ('Health score', _s(h, 'health_label')),
        ('Grade', _s(h, 'grade')),
        ('Overall', _s(h, 'overall_label')),
        ('Rank', '${_s(h, 'rank')} of ${_s(h, 'cohort_size')}'),
        ('Percentile', _s(h, 'percentile_label')),
      ],
      tables: tables,
      timeText: timeText,
      trend: trend.length > 1
          ? [
              for (final p in trend)
                TrendPoint(
                  '${_s(p, 'title')} · ${_s(p, 'date_label')}',
                  '${_s(p, 'overall_label')} · ${_s(p, 'health_label')}',
                  asBool(p['current']),
                ),
            ]
          : const [],
      gaps: [for (final g in asMapList(h['gaps'])) _s(g, 'text')],
      next: next.isEmpty
          ? null
          : NextAssessment(
              _s(next, 'uuid'),
              _s(next, 'title'),
              asStr(next['type']),
            ),
    );
  }

  /// Label / value pairs; the first (health score) is shown bold.
  final List<(String, String)> summary;
  final List<HealthTable> tables;
  final String? timeText;
  final List<TrendPoint> trend;
  final List<String> gaps;
  final NextAssessment? next;
}

/// One submitted attempt's result page.
class AssessmentResult {
  const AssessmentResult({
    this.scopeLabel = '',
    this.number = 0,
    this.score,
    this.maxScore,
    this.percent,
    this.accuracy,
    this.timeTaken = '',
    this.passed,
    this.passPercentage,
    this.effective,
    this.health,
    this.certificateUuid,
  });

  factory AssessmentResult.fromJson(Map<String, dynamic> d) {
    final a = asMap(d['attempt']);
    final eff = asMap(d['effective']);
    return AssessmentResult(
      scopeLabel: asStr(d['scope_label']) ?? '',
      number: asInt(a['number']) ?? 0,
      score: a['score'],
      maxScore: a['max_score'],
      percent: a['percent'],
      accuracy: a['accuracy'],
      timeTaken: asStr(a['time_taken']) ?? '—',
      passed: a['passed'] == null ? null : asBool(a['passed']),
      passPercentage: asDouble(d['pass_percentage']),
      effective: eff.isEmpty ? null : EffectiveScore.fromJson(eff),
      health: HealthReport.fromJson(asMap(d['health'])),
      certificateUuid: asStr(asMap(d['certificate'])['uuid']),
    );
  }

  final String scopeLabel;
  final int number;
  final Object? score;
  final Object? maxScore;
  final Object? percent;
  final Object? accuracy;
  final String timeTaken;
  final bool? passed;
  final double? passPercentage;
  final EffectiveScore? effective;
  final HealthReport? health;
  final String? certificateUuid;
}
