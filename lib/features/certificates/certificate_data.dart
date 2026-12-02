import '../../core/config/env.dart';
import '../../core/util/json.dart';

/// The public record behind a certificate: `GET /certificates/{uuid}` and
/// `GET /certificates/lookup`.
class CertificateRecord {
  const CertificateRecord({
    this.shortCode,
    this.type,
    this.title,
    this.issuedAt,
    this.typeLabel,
    this.studentName,
    this.contestName,
    this.levelName,
    this.campus,
    this.classLabel,
    this.category,
    this.issuedLabel,
    this.marks,
    this.maxMarks,
    this.percent,
    this.timeLabel,
    this.showResult = false,
    this.ranks = const {},
    this.verifyUrl,
  });

  factory CertificateRecord.fromJson(Map<String, dynamic> d) {
    final cert = asMap(d['certificate']);
    final sheet = asMap(d['sheet']);
    String? s(String k) => asStr(sheet[k]);
    String? number(String k) => s(k)?.replaceFirst(RegExp(r'\.0+$'), '');
    return CertificateRecord(
      shortCode: asStr(cert['short_code']),
      type: asStr(cert['type']),
      title: asStr(cert['title']),
      issuedAt: asStr(cert['issued_at']),
      typeLabel: s('type_label'),
      studentName: s('student_name'),
      contestName: s('contest_name'),
      levelName: s('level_name'),
      campus: s('campus'),
      classLabel: s('class_label'),
      category: s('category'),
      issuedLabel: s('issued_label'),
      marks: number('marks'),
      maxMarks: number('max_marks'),
      percent: number('percent'),
      timeLabel: s('time_label'),
      showResult: asBool(sheet['show_result']),
      ranks: {
        for (final k in const ['rank_national', 'rank_state', 'rank_category'])
          if (asInt(sheet[k]) != null) k: asInt(sheet[k])!,
      },
      verifyUrl: Env.media(asStr(d['web_verify_url'])),
    );
  }

  final String? shortCode;
  final String? type;
  final String? title;
  final String? issuedAt;
  final String? typeLabel;
  final String? studentName;
  final String? contestName;
  final String? levelName;
  final String? campus;
  final String? classLabel;
  final String? category;
  final String? issuedLabel;
  final String? marks;
  final String? maxMarks;
  final String? percent;
  final String? timeLabel;
  final bool showResult;

  /// rank_national / rank_state / rank_category -> number.
  final Map<String, int> ranks;
  final String? verifyUrl;

  String get heading => typeLabel ?? type ?? 'Certificate';
  String? get what => contestName ?? title;

  List<(String, String)> get scoreRows => [
    if (showResult && marks != null && maxMarks != null)
      ('Marks', '$marks / $maxMarks'),
    if (showResult && percent != null) ('Score', '$percent%'),
    if (showResult && timeLabel != null) ('Time', timeLabel!),
  ];

  List<(String, String)> get rankRows => [
    if (showResult)
      for (final (label, key) in const [
        ('National rank', 'rank_national'),
        ('State rank', 'rank_state'),
        ('Category rank', 'rank_category'),
      ])
        if (ranks[key] != null) (label, '#${ranks[key]}'),
  ];

  List<(String, String)> get detailRows => [
    if (campus != null) ('Campus', campus!),
    if (classLabel != null) ('Class', classLabel!),
    if (category != null) ('Category', category!),
    if (issuedLabel != null) ('Issued on', issuedLabel!),
    if (shortCode != null) ('Certificate code', shortCode!),
  ];
}
