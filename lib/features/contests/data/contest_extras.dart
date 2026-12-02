import '../../../core/config/env.dart';
import '../../../core/util/json.dart';

/// Content blocks of `GET /contests/{uuid}` beyond the core contest fields
/// (promo video, FAQs, page/award sections, partners, ceremony, gallery,
/// related). Every field is optional and parsing never throws, so older or
/// partially filled responses still render.

class PromoVideo {
  const PromoVideo({required this.youtubeId, this.posterUrl, this.url});
  final String youtubeId;
  final String? posterUrl;
  final String? url;

  String get poster =>
      posterUrl ?? 'https://img.youtube.com/vi/$youtubeId/hqdefault.jpg';

  static PromoVideo? from(Object? v) {
    final m = asMap(v);
    final id =
        asStr(m['youtube_id']) ??
        _idFromUrl(asStr(m['embed_url']) ?? asStr(m['url']));
    if (id == null) return null;
    return PromoVideo(
      youtubeId: id,
      posterUrl: asStr(m['poster_url']),
      url: asStr(m['url']),
    );
  }

  static String? _idFromUrl(String? u) => u == null
      ? null
      : RegExp(
          r'(?:embed/|shorts/|watch\?v=|youtu\.be/)([A-Za-z0-9_-]{6,})',
        ).firstMatch(u)?.group(1);
}

class PageSection {
  const PageSection({
    required this.heading,
    this.bodyHtml,
    this.columns = const [],
    this.rows = const [],
    this.iconUrl,
  });
  final String heading;
  final String? bodyHtml;
  final List<String> columns;
  final List<List<String>> rows;
  final String? iconUrl;
  bool get isTable => columns.isNotEmpty || rows.isNotEmpty;

  static List<PageSection> list(Object? v) => [
    for (final s in asMapList(v))
      if ((asStr(s['heading']) ?? '').isNotEmpty)
        PageSection(
          heading: asStr(s['heading'])!,
          bodyHtml: asStr(s['body_html']),
          iconUrl: Env.media(asStr(s['icon_url'])),
          columns: [
            for (final c
                in (s['columns'] is List ? s['columns'] as List : const []))
              '$c',
          ],
          rows: [
            for (final r in (s['rows'] is List ? s['rows'] as List : const []))
              if (r is List) [for (final c in r) '${c ?? ''}'],
          ],
        ),
  ];
}

class FaqItem {
  const FaqItem(this.q, this.a);
  final String q, a;

  static List<FaqItem> list(Object? v) => [
    for (final f in asMapList(v))
      if ((asStr(f['question']) ?? '').isNotEmpty)
        FaqItem(asStr(f['question'])!, asStr(f['answer']) ?? ''),
  ];
}

class Partner {
  const Partner(this.name, this.role, this.logoUrl);
  final String name;
  final String role; // organiser | collaboration | supporter
  final String? logoUrl;

  String get roleLabel => switch (role) {
    'organiser' => 'Organiser',
    'collaboration' => 'In collaboration',
    'supporter' => 'Supported by',
    _ => '',
  };

  static List<Partner> list(Object? v) => [
    for (final p in asMapList(v))
      if ((asStr(p['name']) ?? '').isNotEmpty)
        Partner(
          asStr(p['name'])!,
          asStr(p['role']) ?? '',
          Env.media(asStr(p['logo_url'])),
        ),
  ];
}

/// Related / featured contest card (sidebar feeds).
class SideContest {
  const SideContest({
    required this.slug,
    required this.name,
    this.uuid,
    this.typeLabel,
    this.feeLabel,
    this.statusLabel,
    this.imageUrl,
    this.description,
  });
  final String? uuid;
  final String slug;
  final String name;
  final String? typeLabel;
  final String? feeLabel;
  final String? statusLabel;
  final String? imageUrl;
  final String? description;

  static List<SideContest> list(Object? v) => [
    for (final c in asMapList(v))
      if ((asStr(c['name']) ?? '').isNotEmpty)
        SideContest(
          uuid: asStr(c['uuid']),
          slug: asStr(c['slug']) ?? '',
          name: asStr(c['name'])!,
          typeLabel: asStr(c['type_label']),
          feeLabel: asStr(c['fee_label']),
          statusLabel: asStr(c['status_label']),
          imageUrl: Env.media(asStr(c['image_url'])),
          description: asStr(c['short_description']),
        ),
  ];
}

/// Website sidebar feed: articles / events / books. Opens on the website
/// until native modules exist.
class DiscoverItem {
  const DiscoverItem({
    required this.type,
    required this.title,
    this.meta,
    this.imageUrl,
    this.url,
  });
  final String type;
  final String title;
  final String? meta;
  final String? imageUrl;
  final String? url;

  static List<DiscoverItem> list(Object? v) => [
    for (final d in asMapList(v))
      if ((asStr(d['title']) ?? '').isNotEmpty)
        DiscoverItem(
          type: asStr(d['type_label']) ?? asStr(d['type']) ?? '',
          title: asStr(d['title'])!,
          meta: asStr(d['meta']),
          imageUrl: Env.media(asStr(d['image'])),
          url: Env.media(asStr(d['url'])),
        ),
  ];
}

class GalleryCard {
  const GalleryCard({
    this.uuid,
    this.title,
    this.imageUrl,
    this.student,
    this.rank,
    this.inGallery = false,
  });

  /// Has its own Art Exhibition page.
  final bool inGallery;
  final String? uuid;
  final String? title;
  final String? imageUrl;
  final String? student;
  final int? rank;

  static List<GalleryCard> list(Object? v) => [
    for (final g in asMapList(v))
      GalleryCard(
        uuid: asStr(g['uuid']),
        title: asStr(g['title']),
        imageUrl: Env.media(asStr(g['image_url'])),
        student: asStr(g['student']),
        rank: asInt(g['rank']),
        inGallery: asBool(g['in_gallery']),
      ),
  ];
}

class CeremonySection {
  const CeremonySection({
    required this.heading,
    required this.kind,
    this.bodyHtml,
    this.items = const [],
  });
  final String heading;
  final String kind; // text | gallery | ...
  final String? bodyHtml;
  final List<Map<String, dynamic>> items;
}

class Ceremony {
  const Ceremony({
    this.title,
    this.date,
    this.venue,
    this.intro,
    this.heroUrl,
    this.sections = const [],
  });
  final String? title;
  final String? date;
  final String? venue;
  final String? intro;
  final String? heroUrl;
  final List<CeremonySection> sections;

  static Ceremony? from(Object? v) {
    if (v is! Map) return null;
    final m = asMap(v);
    return Ceremony(
      title: asStr(m['title']),
      date: asStr(m['date']),
      venue: asStr(m['venue']),
      intro: asStr(m['intro']),
      heroUrl: Env.media(asStr(m['hero_url'])),
      sections: [
        for (final s in asMapList(m['sections']))
          CeremonySection(
            heading: asStr(s['heading']) ?? '',
            kind: asStr(s['kind']) ?? 'text',
            bodyHtml: asStr(s['body_html']),
            items: [
              for (final i in asMapList(s['items']))
                {
                  ...i,
                  if (i['image_url'] != null)
                    'image_url': Env.media(asStr(i['image_url'])),
                },
            ],
          ),
      ],
    );
  }
}

class ContestExtras {
  const ContestExtras({
    this.video,
    this.faqs = const [],
    this.infoSections = const [],
    this.awardSections = const [],
    this.partners = const [],
    this.ceremony,
    this.gallery = const [],
    this.related = const [],
    this.featured = const [],
    this.discover = const [],
    this.levelsLabel,
    this.format,
  });
  final PromoVideo? video;
  final List<FaqItem> faqs;
  final List<PageSection> infoSections;
  final List<PageSection> awardSections;
  final List<Partner> partners;
  final Ceremony? ceremony;
  final List<GalleryCard> gallery;
  final List<SideContest> related;
  final List<SideContest> featured;
  final List<DiscoverItem> discover;
  final String? levelsLabel;
  final String? format;

  static const empty = ContestExtras();

  factory ContestExtras.fromData(Map<String, dynamic> d) {
    final inc = asMap(d['includes']);
    return ContestExtras(
      video: PromoVideo.from(asMap(d['contest'])['promo_video']),
      faqs: FaqItem.list(d['faqs']),
      infoSections: PageSection.list(d['info_sections']),
      awardSections: PageSection.list(d['award_sections']),
      partners: Partner.list(d['partners']),
      ceremony: Ceremony.from(d['ceremony']),
      gallery: GalleryCard.list(d['results_gallery']),
      related: SideContest.list(d['related']),
      featured: SideContest.list(d['featured']),
      discover: DiscoverItem.list(d['discover']),
      levelsLabel: asStr(inc['levels_label']),
      format: asStr(inc['format']),
    );
  }
}
