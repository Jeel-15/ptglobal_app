// Typed models read the server's answer without ever throwing.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/blog/blog_data.dart';
import 'package:ptglobal_app/features/books/book_data.dart';
import 'package:ptglobal_app/features/gallery/art_data.dart';

void main() {
  test('artwork: badge, auction and counts', () {
    final a = Artwork.fromJson({
      'title': 'Colours',
      'artist': 'Asha',
      'is_winner': 1,
      'winner_rank': '2',
      'views_count': '10',
      'like_count': 4,
      'auction': {'ends_at': '5 Dec', 'note': 'n'},
    });
    expect(a.badge, 'Winner · #2');
    expect(a.views, 10);
    expect(a.auction?.endsAt, '5 Dec');
    expect(Artwork.fromJson({}).auction, isNull);
    expect(ArtCard.fromJson({'auction_live': true}).badge, 'Apply to buy');
    expect(ArtCard.fromJson({}).badge, isNull);
  });

  test('books: paid from the label, related cards, empty answer', () {
    final b = BookDetail.fromJson({
      'slug': 'a',
      'title': 'A',
      'author': 'Me',
      'publisher': 'Pub',
      'fee_label': 'INR 99.00',
      'can_read': false,
      'related': [
        {'slug': 'b', 'title': 'B', 'fee_label': 'Free'},
        'junk',
      ],
    });
    expect(b.card.isPaid, isTrue);
    expect(b.byLine, 'Me · Pub');
    expect(b.related.single.isPaid, isFalse);
    expect(BookDetail.fromJson({}).title, '');
    expect(
      BookCategory.fromJson({'name': 'Maths', 'books': 1}).label,
      'Maths (1)',
    );
  });

  test('article: sections, points joined, blank lines dropped', () {
    final a = Article.fromJson({
      'article': {
        'title': 'T',
        'author': 'Au',
        'lead': ['one', ' ', 'two'],
        'points_left': ['p1'],
        'points_right': ['p2'],
        'box_title': 'Box',
        'tags': ['x'],
      },
      'related': [
        {'slug': 's', 'title': 'R', 'author': 'Au', 'date': 'Today'},
      ],
    });
    expect(a.lead, ['one', 'two']);
    expect(a.points, ['p1', 'p2']);
    expect(a.hasBox, isTrue);
    expect(a.related.single.byLine, 'Au · Today');
    expect(Article.fromJson({}).hasBox, isFalse);
  });
}
