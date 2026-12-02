import '../../core/config/env.dart';
import '../../core/util/json.dart';

/// A story in a list.
class ArticleCard {
  const ArticleCard({
    required this.slug,
    required this.title,
    this.category,
    this.author,
    this.date,
    this.thumb,
  });

  factory ArticleCard.fromJson(Map<String, dynamic> j) => ArticleCard(
    slug: asStr(j['slug']) ?? '',
    title: asStr(j['title']) ?? '',
    category: asStr(j['category']),
    author: asStr(j['author']),
    date: asStr(j['date']),
    thumb: Env.media(asStr(j['thumb'])),
  );

  final String slug;
  final String title;
  final String? category;
  final String? author;
  final String? date;
  final String? thumb;

  /// "Author · date", whichever exist.
  String get byLine => [author, date].whereType<String>().join(' · ');
}

/// One article with its sections in the website's order.
class Article {
  const Article({
    required this.title,
    this.author = '',
    this.date,
    this.read,
    this.role,
    this.bio,
    this.hero,
    this.lead = const [],
    this.boxTitle,
    this.boxText,
    this.points = const [],
    this.boxNote,
    this.after,
    this.pull,
    this.later,
    this.grid = const [],
    this.close = const [],
    this.tags = const [],
    this.related = const [],
  });

  factory Article.fromJson(Map<String, dynamic> d) {
    final a = asMap(d['article']);
    List<String> strings(String key) => [
      if (a[key] is List)
        for (final v in a[key] as List)
          if (v is String && v.trim().isNotEmpty) v,
    ];
    return Article(
      title: asStr(a['title']) ?? '',
      author: asStr(a['author']) ?? '',
      date: asStr(a['date']),
      read: asStr(a['read']),
      role: asStr(a['role']),
      bio: asStr(a['bio']),
      hero: Env.media(asStr(a['hero'])),
      lead: strings('lead'),
      boxTitle: asStr(a['box_title']),
      boxText: asStr(a['box_text']),
      points: [...strings('points_left'), ...strings('points_right')],
      boxNote: asStr(a['box_note']),
      after: asStr(a['after']),
      pull: asStr(a['pull']),
      later: asStr(a['later']),
      grid: [for (final g in strings('grid')) ?Env.media(g)],
      close: strings('close'),
      tags: strings('tags'),
      related: [
        for (final r in asMapList(d['related'])) ArticleCard.fromJson(r),
      ],
    );
  }

  final String title;
  final String author;
  final String? date;
  final String? read;
  final String? role;
  final String? bio;
  final String? hero;
  final List<String> lead;
  final String? boxTitle;
  final String? boxText;
  final List<String> points;
  final String? boxNote;
  final String? after;
  final String? pull;
  final String? later;
  final List<String> grid;
  final List<String> close;
  final List<String> tags;
  final List<ArticleCard> related;

  bool get hasBox => boxTitle != null || boxText != null || points.isNotEmpty;
}
