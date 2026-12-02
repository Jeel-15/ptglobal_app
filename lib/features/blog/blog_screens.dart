import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../explore/kit.dart';
import 'blog_data.dart';
import '../explore/poster.dart';

void _openArticle(BuildContext context, ArticleCard a) => Navigator.of(
  context,
).push(FadeUpRoute(builder: (_) => ArticleScreen(slug: a.slug)));

/// Educator Speaks: one big story, then the rest as rows; search on top.
class BlogScreen extends ConsumerStatefulWidget {
  const BlogScreen({super.key});

  @override
  ConsumerState<BlogScreen> createState() => _BlogState();
}

class _BlogState extends ConsumerState<BlogScreen> {
  late final Paged<ArticleCard> _paged;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _paged = Paged<ArticleCard>((page) async {
      final r = await ref
          .read(apiProvider)
          .get('/blog', query: {'page': page, if (_q.isNotEmpty) 'q': _q});
      return PageResult([
        for (final j in asMapList(r.data['articles'])) ArticleCard.fromJson(j),
      ], asInt((r.meta ?? const {})['last_page']) ?? 1);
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
          final items = _paged.items;
          final feature = _q.isEmpty && items.isNotEmpty ? items.first : null;
          final rest = feature == null ? items : items.skip(1).toList();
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
                            'Educator Speaks',
                            style: PtgText.display(26, weight: 700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: TextField(
                      textInputAction: TextInputAction.search,
                      onChanged: (v) {
                        if (v.isEmpty && _q.isNotEmpty) {
                          _q = '';
                          _paged.reset();
                        }
                      },
                      onSubmitted: (v) {
                        _q = v.trim();
                        _paged.reset();
                      },
                      decoration: InputDecoration(
                        hintText: 'Search articles',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(color: Ptg.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(
                            color: Ptg.line,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (feature != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      child: _Feature(article: feature),
                    ),
                  ),
                SliverList.builder(
                  itemCount: rest.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: ArticleRow(article: rest[i]),
                  ),
                ),
                PagedFooter(
                  paged: _paged,
                  emptyTitle: 'No articles found',
                  emptyBody: _q.isEmpty
                      ? 'Published stories will appear here.'
                      : 'Nothing matches "$_q". Try another word.',
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _Feature extends StatelessWidget {
  const _Feature({required this.article});
  final ArticleCard article;

  @override
  Widget build(BuildContext context) {
    final title = article.title;
    return Pressable(
      onTap: () => _openArticle(context, article),
      scale: .98,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Poster(
              title: title,
              url: article.thumb,
              width: double.infinity,
              height: 270,
              radius: 0,
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
              ),
            ),
            if (article.category != null)
              Positioned(
                top: 12,
                left: 12,
                child: Pill(
                  article.category!,
                  color: Ptg.navy,
                  fill: Colors.white,
                ),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.display(
                      23,
                      weight: 700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    article.byLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(13, weight: 800, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A story as a row: words on the left, small picture on the right.
class ArticleRow extends StatelessWidget {
  const ArticleRow({super.key, required this.article});
  final ArticleCard article;

  @override
  Widget build(BuildContext context) {
    final title = article.title;
    final category = article.category;
    return Pressable(
      onTap: () => _openArticle(context, article),
      scale: .98,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Ptg.line, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (category != null)
                    Text(
                      category.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PtgText.body(
                        11.5,
                        weight: 900,
                        color: Ptg.tealDark,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.display(17, weight: 700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    article.byLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Poster(
              title: title,
              url: article.thumb,
              width: 92,
              height: 92,
              radius: 16,
            ),
          ],
        ),
      ),
    );
  }
}

final articleProvider = FutureProvider.autoDispose.family<Article, String>(
  (ref, slug) async =>
      Article.fromJson((await ref.watch(apiProvider).get('/blog/$slug')).data),
  retry: (_, _) => null,
);

/// One article, its sections in the website's order, set for easy reading.
class ArticleScreen extends ConsumerWidget {
  const ArticleScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(articleProvider(slug));
    final d = async.value;
    if (d != null) return _body(context, d);
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: AsyncView<Article>(
        value: async,
        data: (d) => _body(context, d),
        errorText: 'Could not load this article.',
        onRetry: () => ref.invalidate(articleProvider(slug)),
      ),
    );
  }

  Widget _body(BuildContext context, Article a) {
    final title = a.title;
    final note = PtgText.body(13.5, color: Ptg.muted, weight: 700);
    final text = PtgText.body(16.5, weight: 600).copyWith(height: 1.65);
    Widget para(String value) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(value, style: text),
    );
    Widget image(String? url) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Poster(
        title: title,
        url: url,
        width: double.infinity,
        height: 200,
        radius: 18,
      ),
    );
    final points = a.points;
    final related = a.related;
    final author = a.author;
    final byline = [a.date, a.read].whereType<String>();
    return HeroScaffold(
      heroHeight: 270,
      hero: Poster(
        title: title,
        url: a.hero,
        width: double.infinity,
        height: double.infinity,
        radius: 0,
      ),
      children: [
        const SizedBox(height: 2),
        Text(
          title,
          style: PtgText.display(28, weight: 700).copyWith(height: 1.2),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Ptg.tintTeal,
              child: Text(
                author.isEmpty ? '?' : author.characters.first.toUpperCase(),
                style: PtgText.display(16, weight: 700, color: Ptg.tealDark),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(author, style: PtgText.body(14.5, weight: 900)),
                  Text(byline.join(' · '), style: note),
                ],
              ),
            ),
          ],
        ),
        for (final p in a.lead) para(p),
        if (a.hasBox)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 20),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Ptg.tintTeal,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (a.boxTitle != null)
                  Text(a.boxTitle!, style: PtgText.display(19, weight: 700)),
                if (a.boxText != null) para(a.boxText!),
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Icon(Icons.circle, size: 8, color: Ptg.teal),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(p, style: text)),
                      ],
                    ),
                  ),
                if (a.boxNote != null) para(a.boxNote!),
              ],
            ),
          ),
        if (a.after != null) para(a.after!),
        if (a.pull != null)
          Container(
            margin: const EdgeInsets.only(top: 20),
            padding: const EdgeInsets.only(left: 16),
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: Ptg.orange, width: 4)),
            ),
            child: Text(
              a.pull!,
              style: PtgText.display(
                21,
                weight: 600,
                color: Ptg.navy,
              ).copyWith(height: 1.4),
            ),
          ),
        if (a.later != null) para(a.later!),
        for (final g in a.grid) image(g),
        for (final p in a.close) para(p),
        if (a.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in a.tags)
                  Pill('#$t', color: Ptg.navy, fill: Ptg.line),
              ],
            ),
          ),
        if (a.role != null || a.bio != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 24),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Ptg.line, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('About the author', style: note),
                const SizedBox(height: 4),
                Text(author, style: PtgText.display(18, weight: 700)),
                if (a.role != null) Text(a.role!, style: note),
                if (a.bio != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(a.bio!, style: PtgText.body(14.5, weight: 600)),
                  ),
              ],
            ),
          ),
        if (related.isNotEmpty) ...[
          const SectionTitle('Keep reading'),
          for (final r in related)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ArticleRow(article: r),
            ),
        ],
      ],
    );
  }
}
