import 'dart:async';

import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../../contests/data/contest_models.dart';

class DashStat {
  const DashStat(this.label, this.value, this.icon);
  final String label;
  final int value;
  final String icon;
}

class NextAction {
  const NextAction({
    required this.key,
    required this.title,
    required this.detail,
    required this.cta,
    required this.tone,
    this.icon = '',
    this.url,
  });
  final String icon;
  final String? url;
  final String key;
  final String title;
  final String detail;
  final String cta;
  final String tone; // orange | teal | navy
}

class JourneyLevel {
  const JourneyLevel({
    required this.index,
    required this.levelId,
    required this.name,
    required this.status,
    required this.state,
    this.passMark,
    this.lockReason,
    this.percent,
    this.materials = const [],
    this.attemptUuid,
  });
  final String? attemptUuid;
  final int index;
  final int levelId;
  final String name;
  final String status;

  /// is-done | is-current | is-locked | other
  final String state;
  final String? passMark;
  final String? lockReason;
  final double? percent;
  final List<Map<String, dynamic>> materials;

  bool get done => state == 'is-passed' || state == 'is-done';
  bool get current => state == 'is-open' || state == 'is-current';
  bool get failed => state == 'is-failed';
  bool get locked => state == 'is-locked';
}

class Journey {
  const Journey({
    required this.registrationId,
    required this.contestName,
    required this.levels,
    this.category,
    this.image,
    this.status,
    this.paymentStatus,
    this.srn,
    this.progressLabel,
    this.headline,
    this.summary,
    this.doneCount = 0,
    this.totalLevels = 0,
    this.remainingCount = 0,
    this.progressPct = 0,
    this.ctaLabel,
    this.tone,
    this.slug,
    this.contestUuid,
  });
  final String? contestUuid;
  final int registrationId;
  final String contestName;
  final List<JourneyLevel> levels;
  final String? category;
  final String? image;
  final String? status;
  final String? paymentStatus;
  final String? srn;
  final String? progressLabel;
  final String? headline;
  final String? summary;
  final int doneCount;
  final int totalLevels;
  final int remainingCount;
  final int progressPct;
  final String? ctaLabel;
  final String? tone;
  final String? slug;

  /// Every level of this contest is passed.
  bool get allPassed => totalLevels > 0 && doneCount >= totalLevels;

  /// An open level that was already attempted without passing.
  bool get retryPending =>
      !allPassed &&
      levels.any((l) => l.current && l.status.toLowerCase().contains('retry'));

  factory Journey.fromJson(Map<String, dynamic> j) {
    final url = asStr(j['show_url']) ?? asStr(j['cta_url']) ?? '';
    // While retakes remain the server still calls a passed level "startable"
    // and says "Start Level 1". Say what is actually true instead.
    final total = asInt(j['total_levels']) ?? 0;
    final passed = total > 0 && (asInt(j['done_count']) ?? 0) >= total;
    final retry =
        !passed &&
        asMapList(j['levels']).any(
          (l) =>
              asStr(l['state']) == 'is-open' &&
              (asStr(l['status']) ?? '').toLowerCase().contains('retry'),
        );
    final window = passed ? null : opensLabel(asMapList(j['levels']));
    String? start(String? v) =>
        retry ? v?.replaceFirst(RegExp(r'^Start '), 'Retry ') : v;
    return Journey(
      registrationId: asInt(j['registration_id']) ?? 0,
      contestUuid: asStr(j['contest_uuid']),
      contestName: asStr(j['contest_name']) ?? 'Contest',
      category: asStr(j['category']),
      image: Env.media(asStr(j['image'])),
      status: asStr(j['status']),
      paymentStatus: asStr(j['payment_status']),
      srn: asStr(j['srn']),
      progressLabel: passed
          ? 'All levels passed'
          : window ?? (retry ? 'Retry available' : asStr(j['progress_label'])),
      headline: passed
          ? 'Great work — check results and certificates when published.'
          : start(asStr(j['headline'])),
      summary: asStr(j['summary']),
      doneCount: asInt(j['done_count']) ?? 0,
      totalLevels: asInt(j['total_levels']) ?? 0,
      remainingCount: asInt(j['remaining_count']) ?? 0,
      progressPct: asInt(j['progress_pct']) ?? 0,
      ctaLabel: passed ? 'View contest' : start(asStr(j['cta_label'])),
      tone: passed ? 'teal' : asStr(j['tone']),
      slug: Uri.tryParse(url)?.pathSegments.lastOrNull,
      levels: [
        for (final l in asMapList(j['levels']))
          JourneyLevel(
            index: asInt(l['index']) ?? 0,
            levelId: asInt(l['level_id']) ?? 0,
            name: asStr(l['name']) ?? 'Level',
            status: asStr(l['status']) ?? '',
            state: asStr(l['state']) ?? '',
            passMark: asStr(l['pass_mark']),
            lockReason: asStr(l['lock_reason']),
            percent: asDouble(l['percent']),
            materials: _materials(l['reading_materials']),
            attemptUuid: asStr(l['attempt_uuid']),
          ),
      ],
    );
  }
}

/// Dashboard reading rows carry only `title`, `href` and `locked`; the file
/// API needs the material id, which is the last part of the web link
/// (`/contests/{slug}/reading/{id}`).
List<Map<String, dynamic>> _materials(Object? v) => [
  for (final m in asMapList(v))
    {
      ...m,
      'id':
          asInt(m['id']) ??
          asInt(
            RegExp(
              r'/reading/(\d+)',
            ).firstMatch(asStr(m['href']) ?? '')?.group(1),
          ),
    },
];

/// Before (or after) the contest window the server only says "Next level
/// locked"; the date is inside `lock_reason` ("... Opens 16 Dec 2026 00:00").
/// Returns "Opens 16 Dec 2026" / "Contest closed", or null when a level can
/// be played or the lock has another cause.
String? opensLabel(List<Map<String, dynamic>> levels, {DateTime? now}) {
  if (levels.any((l) => asStr(l['state']) == 'is-open')) return null;
  final re = RegExp(
    r'Opens (\d{1,2} [A-Za-z]{3} \d{4})(?: \d{2}:\d{2})?(?:\D+(\d{1,2} [A-Za-z]{3} \d{4}) (\d{2}:\d{2}))?',
  );
  for (final l in levels) {
    final m = re.firstMatch(asStr(l['lock_reason']) ?? '');
    if (m == null) continue;
    if (m.group(2) != null) {
      try {
        final end = DateFormat(
          'd MMM yyyy HH:mm',
          'en_US',
        ).parse('${m.group(2)} ${m.group(3)}');
        if ((now ?? DateTime.now()).isAfter(end)) return 'Contest closed';
      } catch (_) {}
    }
    return 'Opens ${m.group(1)}';
  }
  return null;
}

class CertItem {
  const CertItem({
    required this.uuid,
    required this.title,
    this.contest,
    this.level,
    this.issuedAt,
    this.verifyUrl,
    this.available = true,
  });

  /// false = issued but results not published yet (web: "Available after results are published.").
  final bool available;
  final String? verifyUrl;
  final String uuid;
  final String title;
  final String? contest;
  final String? level;
  final String? issuedAt;

  factory CertItem.fromJson(Map<String, dynamic> j) => CertItem(
    uuid: asStr(j['uuid']) ?? '',
    title: asStr(j['title']) ?? 'Certificate',
    contest: asStr(j['contest']),
    level: asStr(j['level']),
    issuedAt: asStr(j['issued_at']),
    verifyUrl: Env.media(asStr(j['verify_url'])),
    available: j['available'] == null ? true : asBool(j['available']),
  );
}

/// One row of the website's "Recent scores".
class ScoreBar {
  const ScoreBar({
    required this.label,
    required this.percent,
    this.when,
    this.passed = false,
    this.published = false,
  });
  final String label;
  final int percent;
  final String? when;
  final bool passed;
  final bool published;

  factory ScoreBar.fromJson(Map<String, dynamic> j) => ScoreBar(
    label: asStr(j['label']) ?? '',
    percent: (asDouble(j['value'])?.round() ?? 0).clamp(0, 100),
    when: asStr(j['when']),
    passed: asBool(j['passed']),
    published: asBool(j['published']),
  );
}

class Dashboard {
  const Dashboard({
    this.scores = const [],
    this.bestPercent = 0,
    this.matched = const [],
    this.journeys = const [],
    this.certificates = const [],
    this.avatarUrl,
    this.campusLine,
    required this.stats,
    required this.upcoming,
    required this.actions,
    required this.completionPercent,
    required this.completionLabel,
    required this.missing,
    this.campusName,
    this.academicLine,
    this.registrationsCount = 0,
    this.certificatesCount = 0,
  });

  final List<ScoreBar> scores;
  final List<DashStat> stats;
  final List<ContestSummary> upcoming;
  final List<NextAction> actions;
  final int completionPercent;
  final String completionLabel;
  final List<String> missing;
  final String? campusName;
  final String? academicLine;
  final int registrationsCount;
  final int certificatesCount;
  final int bestPercent;
  final List<ContestSummary> matched;
  final List<Journey> journeys;
  final List<CertItem> certificates;
  final String? avatarUrl;
  final String? campusLine;

  factory Dashboard.fromData(Map<String, dynamic> d) {
    final dash = asMap(d['dashboard']);
    final comp = asMap(d['completion']);
    final student = asMap(d['student']);
    final user = asMap(d['user']);
    final items = asMap(comp['items']);
    final journeys = [
      for (final j in asMapList(dash['journeys'])) Journey.fromJson(j),
    ];
    // Server action keys are `journey-{registrationId}`.
    Journey? journeyFor(String key) {
      for (final j in journeys) {
        if (key == 'journey-${j.registrationId}') return j;
      }
      return null;
    }

    return Dashboard(
      bestPercent: asInt(dash['best_percent']) ?? 0,
      scores: [for (final b in asMapList(dash['bars'])) ScoreBar.fromJson(b)],
      matched: [
        for (final c in asMapList(dash['matched'])) ContestSummary.fromJson(c),
      ],
      journeys: journeys,
      certificates: [
        for (final c in asMapList(d['certificates'])) CertItem.fromJson(c),
      ],
      // The server's placeholder is an SVG; the initials are shown instead.
      avatarUrl: (asStr(user['avatar_url']) ?? '').contains('default-avatar')
          ? null
          : Env.media(asStr(user['avatar_url'])),
      campusLine: asStr(student['campus_name']),
      stats: [
        for (final s in asMapList(dash['stats']))
          DashStat(
            asStr(s['label']) ?? '',
            asInt(s['value']) ?? 0,
            asStr(s['icon']) ?? '',
          ),
      ],
      upcoming: [
        for (final c in asMapList(dash['upcoming'])) ContestSummary.fromJson(c),
      ],
      actions: [
        for (final a in asMapList(dash['next_actions']))
          // A finished contest is not a "next action".
          if (!(journeyFor(asStr(a['key']) ?? '')?.allPassed ?? false))
            NextAction(
              key: asStr(a['key']) ?? '',
              title: journeyFor(asStr(a['key']) ?? '')?.retryPending ?? false
                  ? (asStr(a['title']) ?? '').replaceFirst(
                      RegExp(r'^Start '),
                      'Retry ',
                    )
                  : asStr(a['title']) ?? '',
              detail: asStr(a['detail']) ?? '',
              cta: asStr(a['cta']) ?? 'Open',
              tone: asStr(a['tone']) ?? 'teal',
              icon: asStr(a['icon']) ?? '',
              url: asStr(a['url']),
            ),
      ],
      completionPercent: asInt(comp['percent']) ?? 0,
      completionLabel: asStr(comp['label']) ?? '',
      missing: [
        for (final e in items.entries)
          if (e.value == false) e.key,
      ],
      campusName: asStr(student['campus_name']),
      academicLine: asStr(student['academic_line']),
      registrationsCount: asMapList(d['registrations']).length,
      certificatesCount: asMapList(d['certificates']).length,
    );
  }
}

class DashboardState {
  const DashboardState({
    this.data,
    this.loading = false,
    this.error,
    this.stale = false,
  });
  final Dashboard? data;
  final bool loading;
  final ApiException? error;
  final bool stale;
}

/// Dashboard with stale-while-revalidate: cached copy paints instantly, the
/// network refresh replaces it; if offline the cached copy stays with a note.
class DashboardNotifier extends Notifier<DashboardState> {
  static const _key = 'dashboard';

  @override
  DashboardState build() {
    final cached = ref.read(cacheProvider).read(_key);
    Future.microtask(refresh);
    return cached == null
        ? const DashboardState(loading: true)
        : DashboardState(data: Dashboard.fromData(cached), stale: true);
  }

  Future<void> refresh() async {
    final prev = state;
    state = DashboardState(
      data: prev.data,
      loading: prev.data == null,
      stale: prev.stale,
    );
    try {
      final r = await ref.read(apiProvider).get('/dashboard');
      unawaited(ref.read(cacheProvider).write(_key, r.data));
      state = DashboardState(data: Dashboard.fromData(r.data));
    } on ApiException catch (e) {
      state = DashboardState(data: prev.data, error: e, stale: true);
    }
  }
}

final dashboardProvider = NotifierProvider<DashboardNotifier, DashboardState>(
  DashboardNotifier.new,
);
