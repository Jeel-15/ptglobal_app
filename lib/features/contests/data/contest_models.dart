import 'contest_extras.dart';
import '../../../core/config/env.dart';
import '../../../core/util/json.dart';

/// Row used by lists and dashboard cards. Kept small on purpose: lists can be
/// long, detail data is fetched on demand.
class ContestSummary {
  const ContestSummary({
    required this.id,
    required this.slug,
    required this.name,
    this.uuid,
    this.type,
    this.typeLabel,
    this.audienceLabel,
    this.feeType,
    this.feeLabel,
    this.shortDescription,
    this.imageUrl,
    this.registerBy,
    this.dateRange,
    this.daysLeft,
    this.statusKey,
    this.statusLabel,
    this.actionLabel,
    this.registrationOpen = false,
    this.registrationsCount,
    this.registered = false,
    this.webUrl,
  });

  final int id;
  final String slug;
  final String name;

  /// Dashboard rows do not carry the uuid; resolved through the list API.
  final String? uuid;
  final String? type;
  final String? typeLabel;
  final String? audienceLabel;
  final String? feeType;
  final String? feeLabel;
  final String? shortDescription;
  final String? imageUrl;
  final String? registerBy;
  final String? dateRange;
  final int? daysLeft;
  final String? statusKey;
  final String? statusLabel;
  final String? actionLabel;
  final bool registrationOpen;
  final int? registrationsCount;
  final bool registered;

  /// Public web page of the contest (used for content the API does not expose yet).
  final String? webUrl;

  bool get isFree => feeType == 'free';

  factory ContestSummary.fromJson(Map<String, dynamic> j) => ContestSummary(
    id: asInt(j['id']) ?? 0,
    uuid: asStr(j['uuid']),
    slug: asStr(j['slug']) ?? '',
    name: asStr(j['name']) ?? 'Contest',
    type: asStr(j['type']),
    typeLabel: asStr(j['type_label']) ?? asStr(j['type']),
    audienceLabel: asStr(j['audience_label']),
    feeType: asStr(j['fee_type']),
    feeLabel: asStr(j['fee_label']),
    shortDescription: asStr(j['short_description']),
    imageUrl: Env.media(asStr(j['image_url'])),
    registerBy: asStr(j['register_by']) ?? asStr(j['when']),
    dateRange: asStr(j['date_range']),
    daysLeft: asInt(j['days_left']),
    statusKey: asStr(j['status_key']),
    statusLabel: asStr(j['status_label']),
    actionLabel: asStr(j['action_label']),
    registrationOpen: asBool(j['registration_open']),
    registrationsCount: asInt(j['registrations_count']),
    registered: asBool(j['registered']),
    webUrl: Env.media(asStr(j['web_url'])),
  );
}

class KeyDate {
  const KeyDate(this.label, this.value, this.state);
  final String label;
  final String value;

  /// done | next | upcoming | null
  final String? state;
}

class ContestLevel {
  const ContestLevel({
    required this.id,
    required this.name,
    this.durationMinutes,
    this.passPercent,
    this.certificate = false,
    this.questionsCount,
    this.instructionsHtml,
    this.maxAttempts,
    this.attemptsUsed = 0,
    this.state,
    this.attemptUuid,
  });
  final int id;
  final String name;
  final int? durationMinutes;
  final String? passPercent;
  final bool certificate;
  final int? questionsCount;
  final String? instructionsHtml;
  final int? maxAttempts;
  final int attemptsUsed;

  /// is-open | is-passed | is-failed | is-locked
  final String? state;
  final String? attemptUuid;
}

class ContestDetail {
  const ContestDetail({
    required this.summary,
    required this.description,
    required this.keyDates,
    required this.levels,
    required this.categories,
    required this.canRegister,
    this.categoryOptions = const [],
    this.paymentStatus,
    this.confirmed = false,
    this.banner,
    this.hasDetailsBanner = false,
    this.registrationEndAt,
    this.extras = ContestExtras.empty,
    this.organisedBy,
    this.collaboration,
    this.blockReason,
    this.instructions,
    this.resultDate,
    this.awardDate,
    this.isUpload = false,
    this.resultsPublished = false,
    this.feeTotalLabel,
    this.registrationStatus,
    this.hasBrochure = false,
    this.hasEssayForm = false,
    this.reading = const [],
    this.brochureUrl,
  });

  final ContestSummary summary;
  final String description; // HTML
  final List<KeyDate> keyDates;
  final List<ContestLevel> levels;
  final List<String> categories;
  final bool canRegister;
  final List<(int, String)> categoryOptions;
  final String? paymentStatus;
  final bool confirmed;
  final String? banner;

  /// A dedicated wide details banner (web `details_banner_image`) exists. It is
  /// artwork, so the hero shows it whole instead of dimming and cropping it.
  final bool hasDetailsBanner;
  final String? registrationEndAt;
  final ContestExtras extras;
  final String? organisedBy;
  final String? collaboration;
  final String? blockReason;
  final String? instructions;
  final String? resultDate;
  final String? awardDate;
  final bool isUpload;
  final bool resultsPublished;
  final String? feeTotalLabel;
  final String? registrationStatus;
  final bool hasBrochure;
  final bool hasEssayForm;
  final List<({int id, String title, bool locked})> reading;
  final String? brochureUrl;

  factory ContestDetail.fromData(Map<String, dynamic> d) {
    final c = asMap(d['contest']);
    final fee = asMap(d['fee']);
    final reg = d['registration'];
    return ContestDetail(
      summary: ContestSummary.fromJson({
        ...c,
        'status_label': c['status_label'],
        'registered': reg != null,
      }),
      description: asStr(c['description']) ?? '',
      banner:
          Env.media(asStr(c['details_banner_url'])) ??
          Env.media(asStr(c['banner_url'])),
      hasDetailsBanner: Env.media(asStr(c['details_banner_url'])) != null,
      registrationEndAt: asStr(c['registration_end_at']),
      extras: ContestExtras.fromData(d),
      organisedBy: asStr(c['organised_by']),
      collaboration: asStr(c['collaboration_with']),
      keyDates: [
        for (final k in asMapList(d['key_dates']))
          KeyDate(
            asStr(k['label']) ?? '',
            asStr(k['value']) ?? '',
            asStr(k['state']),
          ),
      ],
      levels: [
        for (final l in asMapList(d['levels']))
          ContestLevel(
            id: asInt(l['id']) ?? 0,
            name: asStr(l['name']) ?? 'Level',
            durationMinutes: asInt(l['duration_minutes']),
            passPercent: asStr(l['pass_percent']),
            certificate: asBool(l['certificate']),
            questionsCount: asInt(l['questions_count']),
            instructionsHtml: asStr(l['instructions_html']),
            maxAttempts: asInt(l['max_attempts']),
            attemptsUsed: asInt(l['attempts_used']) ?? 0,
            state: asStr(l['state']),
            attemptUuid: asStr(l['attempt_uuid']),
          ),
      ],
      categories: [
        for (final k in asMapList(d['categories'])) ?asStr(k['name']),
      ],
      canRegister: asBool(d['can_register']),
      categoryOptions: [
        for (final k in asMapList(d['categories']))
          if (asInt(k['id']) != null)
            (asInt(k['id'])!, asStr(k['name']) ?? 'Category'),
      ],
      paymentStatus: reg is Map ? asStr(reg['payment_status']) : null,
      confirmed: reg is Map && asBool(reg['confirmed']),
      blockReason: asStr(d['scope_block_reason']),
      instructions: asStr(c['student_instructions']),
      resultDate: asStr(c['result_date']),
      awardDate: asStr(c['award_date']),
      isUpload: asBool(c['is_upload']),
      resultsPublished: asBool(c['results_published']),
      feeTotalLabel: asStr(fee['total_label']),
      registrationStatus: reg is Map ? asStr(reg['status']) : null,
      hasBrochure: asBool(c['has_brochure']),
      hasEssayForm: asBool(c['has_essay_form']),
      reading: [
        for (final m in asMapList(d['reading_materials']))
          if (asInt(m['id']) != null)
            (
              id: asInt(m['id'])!,
              title: asStr(m['title']) ?? 'Reading material',
              locked: asBool(m['locked']),
            ),
      ],
      brochureUrl: Env.media(asStr(asMap(d['downloads'])['brochure'])),
    );
  }
}
