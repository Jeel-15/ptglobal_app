import '../../../core/config/env.dart';
import '../../../core/util/json.dart';

class QOption {
  const QOption(this.id, this.text, this.imageUrl);
  final int id;
  final String text;
  final String? imageUrl;
}

class QMedia {
  const QMedia(this.kind, this.src, this.name);
  final String kind; // image | audio | video | ...
  final String src;
  final String? name;
}

/// One question with the student's current answer. Answers are mutable and
/// saved through [QuizRepository.answer]; the server is the source of truth
/// for correctness (never sent before submit).
class QuizQuestion {
  QuizQuestion({
    required this.id,
    required this.type,
    required this.mode,
    required this.statement,
    required this.marks,
    required this.options,
    required this.blankIds,
    required this.matchLeft,
    required this.matchRight,
    required this.orderItems,
    required this.media,
    required this.selected,
    required this.response,
    this.category,
    this.passageId,
  });

  final int id;
  final String type;

  /// options | blanks | match | ordering | numeric | text | media
  final String mode;
  final String statement;
  final double marks;
  final String? category;
  final int? passageId;
  final List<QOption> options;
  final List<int> blankIds;
  final List<(int, String)> matchLeft;
  final List<(int, String)> matchRight;
  final List<(int, String)> orderItems;
  final List<QMedia> media;
  List<int> selected;
  Map<String, dynamic> response;

  /// The server sends a shuffled starting order for ordering questions, so an
  /// order on screen is not an answer until the student drags or keeps it.
  bool orderChosen = false;

  bool get multiple => type == 'msq';

  bool get answered {
    switch (mode) {
      case 'options':
        return selected.isNotEmpty;
      case 'blanks':
        return asMap(
          response['blanks'],
        ).values.any((v) => '$v'.trim().isNotEmpty);
      case 'match':
        return asMap(response['matches']).isNotEmpty;
      case 'ordering':
        return orderChosen &&
            response['order'] is List &&
            (response['order'] as List).isNotEmpty;
      case 'numeric':
        return '${response['numeric'] ?? ''}'.trim().isNotEmpty;
      default:
        return '${response['text'] ?? ''}'.trim().isNotEmpty;
    }
  }

  factory QuizQuestion.fromJson(Map<String, dynamic> j) {
    List<(int, String)> pairs(Object? v, String key) => [
      for (final m in asMapList(v))
        if (asInt(m['id']) != null) (asInt(m['id'])!, asStr(m[key]) ?? ''),
    ];
    final match = asMap(j['match']);
    return QuizQuestion(
      id: asInt(j['id']) ?? 0,
      type: asStr(j['type']) ?? '',
      mode: asStr(j['mode']) ?? 'options',
      statement: asStr(j['statement']) ?? '',
      marks: asDouble(j['marks']) ?? 0,
      category: asStr(j['category']),
      passageId: asInt(j['passage_id']),
      options: [
        for (final o in asMapList(j['options']))
          QOption(
            asInt(o['id']) ?? 0,
            asStr(o['text']) ?? '',
            Env.media(asStr(o['image_url'])),
          ),
      ],
      blankIds: [
        for (final b in asMapList(j['blanks']))
          if (asInt(b['id']) != null) asInt(b['id'])!,
      ],
      matchLeft: pairs(match['left'], 'text'),
      matchRight: pairs(match['right'], 'text'),
      orderItems: pairs(j['order_items'], 'text'),
      media: [
        for (final m in asMapList(j['media']))
          if (asStr(m['src']) != null)
            QMedia(
              asStr(m['kind']) ?? '',
              Env.media(asStr(m['src']))!,
              asStr(m['name']),
            ),
      ],
      selected: [
        for (final s
            in (j['selected'] is List ? j['selected'] as List : const []))
          ?asInt(s),
      ],
      response: asMap(j['response']),
    );
  }
}

class QuizPassage {
  const QuizPassage(
    this.id,
    this.kind,
    this.body,
    this.questionIds, {
    this.listenLimit,
    this.listensUsed = 0,
  });
  final int? listenLimit;
  final int listensUsed;
  bool get isAudio => kind == 'audio';
  final int id;
  final String kind;
  final String? body;
  final List<int> questionIds;
}

class QuizSettings {
  const QuizSettings({
    this.showTimer = true,
    this.showCategory = true,
    this.showMarks = true,
    this.showBack = true,
    this.mustAnswer = false,
    this.allowSkip = true,
    this.showPalette = true,
    this.autoSubmit = true,
  });
  final bool showTimer,
      showCategory,
      showMarks,
      showBack,
      mustAnswer,
      allowSkip,
      showPalette,
      autoSubmit;

  factory QuizSettings.fromJson(Map<String, dynamic> j) {
    bool b(String k, bool d) => j.containsKey(k) ? asBool(j[k]) : d;
    return QuizSettings(
      showTimer: b('show_timer', true),
      showCategory: b('show_category', true),
      showMarks: b('show_marks', true),
      showBack: b('show_back_button', true),
      mustAnswer: b('must_answer_to_proceed', false),
      allowSkip: b('allow_skip', true),
      showPalette: b('show_question_palette', true),
      autoSubmit: b('auto_submit_on_expiry', true),
    );
  }
}

class QuizSession {
  const QuizSession({
    required this.attemptUuid,
    required this.remainingSeconds,
    required this.durationMinutes,
    required this.settings,
    required this.questions,
    required this.passages,
    required this.levelName,
  });
  final String attemptUuid;
  final int remainingSeconds;
  final int durationMinutes;
  final QuizSettings settings;
  final List<QuizQuestion> questions;
  final List<QuizPassage> passages;
  final String levelName;

  QuizPassage? passageFor(QuizQuestion q) {
    for (final p in passages) {
      if (p.id == q.passageId) return p;
    }
    return null;
  }

  factory QuizSession.fromPlay(Map<String, dynamic> play, String levelName) =>
      QuizSession(
        attemptUuid: asStr(play['attempt_uuid']) ?? '',
        remainingSeconds: asInt(play['remaining_seconds']) ?? 0,
        durationMinutes: asInt(play['duration_minutes']) ?? 0,
        settings: QuizSettings.fromJson(asMap(play['play_settings'])),
        questions: [
          for (final q in asMapList(play['questions']))
            QuizQuestion.fromJson(q),
        ],
        passages: [
          for (final p in asMapList(play['passages']))
            QuizPassage(
              asInt(p['id']) ?? 0,
              asStr(p['kind']) ?? 'text',
              asStr(p['body']),
              [
                for (final i
                    in (p['question_ids'] is List
                        ? p['question_ids'] as List
                        : const []))
                  ?asInt(i),
              ],
              listenLimit: asInt(p['listen_limit']),
              listensUsed: asInt(p['listens_used']) ?? 0,
            ),
        ],
        levelName: levelName,
      );
}

class StartResult {
  const StartResult({
    required this.submitted,
    this.session,
    this.attemptUuid,
    this.message = '',
  });
  final bool submitted;
  final QuizSession? session;
  final String? attemptUuid;
  final String message;
}

class AttemptResult {
  const AttemptResult({
    required this.levelName,
    this.score,
    this.maxScore,
    this.percent,
    this.passed = false,
    this.timeTakenSeconds,
    this.message = '',
  });
  final String levelName;
  final double? score;
  final double? maxScore;
  final double? percent;
  final bool passed;
  final int? timeTakenSeconds;
  final String message;

  factory AttemptResult.fromData(Map<String, dynamic> d, String message) {
    final a = asMap(d['attempt']);
    return AttemptResult(
      levelName: asStr(a['level_name']) ?? 'Level',
      score: asDouble(a['score']),
      maxScore: asDouble(a['max_score']),
      percent: asDouble(a['percent']),
      passed: asBool(a['passed']),
      timeTakenSeconds: asInt(a['time_taken_seconds']),
      message: message,
    );
  }
}
