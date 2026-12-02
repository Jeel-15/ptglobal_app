import '../../core/config/env.dart';
import '../../core/util/json.dart';

/// A book on the shelf.
class BookCard {
  const BookCard({
    required this.slug,
    required this.title,
    this.author,
    this.cover,
    this.category,
    this.feeLabel = '',
    this.isPaid = false,
  });

  factory BookCard.fromJson(Map<String, dynamic> j) {
    final fee = asStr(j['fee_label']) ?? '';
    return BookCard(
      slug: asStr(j['slug']) ?? '',
      title: asStr(j['title']) ?? '',
      author: asStr(j['author']),
      cover: Env.media(asStr(j['cover'])),
      category: asStr(j['category']),
      feeLabel: fee,
      isPaid: asBool(j['is_paid']) || (fee.isNotEmpty && fee != 'Free'),
    );
  }

  final String slug;
  final String title;
  final String? author;
  final String? cover;
  final String? category;
  final String feeLabel;
  final bool isPaid;
}

class BookCategory {
  const BookCategory(this.slug, this.name, this.count);

  factory BookCategory.fromJson(Map<String, dynamic> j) => BookCategory(
    asStr(j['slug']) ?? '',
    asStr(j['name']) ?? '',
    asInt(j['books']) ?? 0,
  );

  final String slug;
  final String name;
  final int count;

  String get label => '$name ($count)';
}

/// The book page.
class BookDetail {
  const BookDetail({
    required this.card,
    this.publisher,
    this.excerpt,
    this.description,
    this.totalLabel = '',
    this.defaultGateway,
    this.canRead = false,
    this.hasFile = false,
    this.related = const [],
  });

  factory BookDetail.fromJson(Map<String, dynamic> j) => BookDetail(
    card: BookCard.fromJson(j),
    publisher: asStr(j['publisher']),
    excerpt: asStr(j['excerpt']),
    description: asStr(j['description']),
    totalLabel: asStr(j['total_label']) ?? '',
    defaultGateway: asStr(j['default_gateway']),
    canRead: asBool(j['can_read']),
    hasFile: asBool(j['has_file']),
    related: [for (final r in asMapList(j['related'])) BookCard.fromJson(r)],
  );

  final BookCard card;
  final String? publisher;
  final String? excerpt;
  final String? description;
  final String totalLabel;
  final String? defaultGateway;
  final bool canRead;
  final bool hasFile;
  final List<BookCard> related;

  String get title => card.title;

  /// "Author · Publisher", whichever the book has.
  String get byLine => [card.author, publisher].whereType<String>().join(' · ');
}
