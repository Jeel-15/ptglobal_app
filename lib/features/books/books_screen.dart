import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../explore/kit.dart';
import '../explore/poster.dart';
import 'book_data.dart';
import 'book_screen.dart';

/// The library shelf: category chips and a grid of covers.
class BooksScreen extends ConsumerStatefulWidget {
  const BooksScreen({super.key});

  @override
  ConsumerState<BooksScreen> createState() => _BooksState();
}

class _BooksState extends ConsumerState<BooksScreen> {
  late final Paged<BookCard> _paged;
  String? _category;

  @override
  void initState() {
    super.initState();
    _paged = Paged<BookCard>((page) async {
      final r = await ref
          .read(apiProvider)
          .get('/books', query: {'page': page, 'category': ?_category});
      return PageResult(
        [for (final j in asMapList(r.data['books'])) BookCard.fromJson(j)],
        asInt((r.meta ?? const {})['last_page']) ?? 1,
        {
          'categories': [
            for (final j in asMapList(r.data['categories']))
              BookCategory.fromJson(j),
          ],
        },
      );
    })..reset();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: _paged,
        builder: (context, _) {
          final cats =
              (_paged.extra['categories'] as List?)?.cast<BookCategory>() ??
              const <BookCategory>[];
          final selected = _category == null
              ? 0
              : 1 + cats.indexWhere((c) => c.slug == _category);
          final width = MediaQuery.sizeOf(context).width;
          final columns = width > 900
              ? 5
              : width > 600
              ? 4
              : width < 340
              ? 2
              : 3;
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          return RefreshIndicator(
            color: Ptg.teal,
            onRefresh: _paged.reset,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
                    child: Row(
                      children: [
                        const BackButton(),
                        Expanded(
                          child: Text(
                            'Books',
                            style: PtgText.display(26, weight: 700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (cats.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 8)),
                  SliverToBoxAdapter(
                    child: ChipStrip(
                      labels: ['All', for (final c in cats) c.label],
                      selected: selected < 0 ? 0 : selected,
                      onPick: (i) {
                        _category = i == 0 ? null : cats[i - 1].slug;
                        _paged.reset();
                      },
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                      // Cover (2:3) plus room for title, author and price.
                      mainAxisExtent:
                          ((width - 40 - 12 * (columns - 1)) / columns) * 1.5 +
                          90 * textScale,
                    ),
                    itemCount: _paged.items.length,
                    itemBuilder: (context, i) =>
                        BookTile(book: _paged.items[i]),
                  ),
                ),
                PagedFooter(
                  paged: _paged,
                  emptyTitle: 'No books yet',
                  emptyBody:
                      'Published books will appear here. Check back soon.',
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// One book on the shelf: cover, title, author, price.
class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book, this.width});
  final BookCard book;

  /// Fixed width for sideways rails; null fills its grid cell.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final title = book.title;
    final author = book.author;
    final fee = book.feeLabel;
    final paid = book.isPaid;
    final tile = Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(FadeUpRoute(builder: (_) => BookScreen(slug: book.slug))),
      scale: .97,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 10,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Poster(
                title: title,
                url: book.cover,
                radius: 12,
                book: true,
                printTitle: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PtgText.body(13.5, weight: 900),
          ),
          if (author != null)
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PtgText.body(12, color: Ptg.muted, weight: 700),
            ),
          const Spacer(),
          Text(
            fee,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PtgText.body(
              13,
              weight: 900,
              color: paid ? Ptg.orangeDark : Ptg.tealDark,
            ),
          ),
        ],
      ),
    );
    return width == null ? tile : SizedBox(width: width, child: tile);
  }
}
