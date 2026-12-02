import '../../core/util/json.dart';

class Competency {
  const Competency({
    required this.name,
    this.percentLabel = '',
    this.band = '',
    this.correct = 0,
    this.attempted = 0,
  });

  factory Competency.fromJson(Map<String, dynamic> j) => Competency(
    name: asStr(j['name']) ?? '',
    percentLabel: asStr(j['percent_label']) ?? '',
    band: asStr(j['band']) ?? '',
    correct: asInt(j['correct']) ?? 0,
    attempted: asInt(j['attempted']) ?? 0,
  );

  final String name;
  final String percentLabel;
  final String band;
  final int correct;
  final int attempted;
}

class PassportBadge {
  const PassportBadge(this.name, this.awarded);

  factory PassportBadge.fromJson(Map<String, dynamic> j) =>
      PassportBadge(asStr(j['name']) ?? '', asStr(j['awarded']) ?? '');

  final String name;
  final String awarded;
}

class PassportRank {
  const PassportRank(this.scope, this.rank, this.outOf);

  factory PassportRank.fromJson(Map<String, dynamic> j) => PassportRank(
    asStr(j['scope']) ?? '',
    asInt(j['rank']) ?? 0,
    asInt(j['of']) ?? 0,
  );

  final String scope;
  final int rank;
  final int outOf;

  String get label => 'rank $rank of $outOf';
}

/// `GET /passport`: the website's Passport tab.
class Passport {
  const Passport({
    this.level,
    this.progressLabel = '',
    this.streak = 0,
    this.longest = 0,
    this.competencies = const [],
    this.badges = const [],
    this.ranks = const [],
  });

  factory Passport.fromJson(Map<String, dynamic> j) => Passport(
    level: asStr(j['level']),
    progressLabel: asStr(j['progress_label']) ?? '',
    streak: asInt(j['streak']) ?? 0,
    longest: asInt(j['longest']) ?? 0,
    competencies: [
      for (final c in asMapList(j['competencies'])) Competency.fromJson(c),
    ],
    badges: [for (final b in asMapList(j['badges'])) PassportBadge.fromJson(b)],
    ranks: [for (final r in asMapList(j['ranks'])) PassportRank.fromJson(r)],
  );

  final String? level;
  final String progressLabel;
  final int streak;
  final int longest;
  final List<Competency> competencies;
  final List<PassportBadge> badges;
  final List<PassportRank> ranks;
}
