import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'blog_post_form_screen.dart';
import 'blog_posts_data.dart';

/// The website's Quiz levels page: Active / Inactive tabs, search, the list.
/// Tap a level to see or change it.
class BlogPostsScreen extends ConsumerStatefulWidget {
  const BlogPostsScreen({super.key});

  @override
  ConsumerState<BlogPostsScreen> createState() => _PostsState();
}

class _PostsState extends ConsumerState<BlogPostsScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  BlogFilters _f = const BlogFilters();
  final _search = TextEditingController();
  Timer? _typing;

  static const _tabs = [
    ('', 'All'),
    ('pending_review', 'Pending'),
    ('published', 'Published'),
    ('draft', 'Draft'),
    ('rejected', 'Rejected'),
  ];

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(blogPostsRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(BlogFilters f) {
    _typing?.cancel();
    setState(() => _f = f);
    _paged.reset();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _f.search) _apply(_f.copy(search: v.trim()));
    });
  }

  Map<String, dynamic> get _counts => asMap(_paged.extra['counts']);
  BlogCan get _can => _paged.extra['can'] as BlogCan? ?? const BlogCan();

  Future<void> _form([Map<String, dynamic>? post]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlogPostFormScreen(
          id: asInt(post?['id']),
          can: _can,
          statuses: asMapList(_paged.extra['statuses']),
        ),
      ),
    );
    if (done == true && mounted) unawaited(_paged.reset());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          AdmHero(
            title: 'Blog posts',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_counts['all']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add blog post',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: _form,
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                onSubmitted: (v) => _apply(_f.copy(search: v.trim())),
                style: AdmText.body(),
                decoration: InputDecoration(
                  hintText: 'Search title or category',
                  fillColor: Colors.white,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 21,
                    color: Adm.muted,
                  ),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Adm.muted,
                          ),
                          onPressed: () {
                            _search.clear();
                            _apply(_f.copy(search: ''));
                          },
                        ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: AdmTabs(
              tabs: [
                for (final t in _tabs)
                  (
                    t.$1,
                    t.$2,
                    asInt(_counts[t.$1.isEmpty ? 'all' : t.$1]) ?? 0,
                    switch (t.$1) {
                      'pending_review' => AdmTone.warn,
                      'published' => AdmTone.ok,
                      'rejected' => AdmTone.bad,
                      _ => AdmTone.neutral,
                    },
                  ),
              ],
              selected: _tabs.indexWhere((t) => t.$1 == _f.status).clamp(0, 9),
              onPick: (i) => _apply(_f.copy(status: _tabs[i].$1)),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: RefreshIndicator(
                onRefresh: _paged.reset,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No blog posts',
                      emptyBody: _f.search.isEmpty && _f.status.isEmpty
                          ? 'Blog posts will show here.'
                          : 'No post matches this tab or search.',
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _row(Map<String, dynamic> p) {
    final status = asStr(p['status']) ?? '';
    final tone = switch (status) {
      'published' => AdmTone.ok,
      'pending_review' => AdmTone.warn,
      'rejected' => AdmTone.bad,
      _ => AdmTone.neutral,
    };
    final url = asStr(p['cover_url']);
    const fallback = AdmIconTile(Icons.article_rounded);
    return AdmPanel(
      children: [
        AdmRow(
          leading: url == null
              ? fallback
              : ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    url,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  ),
                ),
          title: '${p['title']}',
          subtitle: [
            if ((asStr(p['category']) ?? '').isNotEmpty) '${p['category']}',
            if ((asStr(p['created']) ?? '').isNotEmpty) '${p['created']}',
          ].join(' · '),
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge('${p['status_label']}', tone: tone),
              AdmBadge('${p['source']}'),
            ],
          ),
          onTap: () => _form(p),
        ),
      ],
    );
  }
}
