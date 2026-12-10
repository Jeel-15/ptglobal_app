import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'book_category_form_screen.dart';
import 'book_categories_data.dart';

/// The website's Book categories page: newest first, search.
class BookCategoriesScreen extends ConsumerStatefulWidget {
  const BookCategoriesScreen({super.key});

  @override
  ConsumerState<BookCategoriesScreen> createState() => _CategoriesState();
}

class _CategoriesState extends ConsumerState<BookCategoriesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(bookCategoriesRepoProvider).list(_search, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _box.dispose();
    super.dispose();
  }

  void _apply(String v) {
    _typing?.cancel();
    setState(() => _search = v);
    _paged.reset();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _search) _apply(v.trim());
    });
  }

  BookCategoryCan get _can =>
      _paged.extra['can'] as BookCategoryCan? ?? const BookCategoryCan();

  Future<void> _form([Map<String, dynamic>? category]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookCategoryFormScreen(category: category, can: _can),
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
            title: 'Book categories',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add book category',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: _form,
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: _box,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                onSubmitted: (v) => _apply(v.trim()),
                style: AdmText.body(),
                decoration: InputDecoration(
                  hintText: 'Search name, code or slug',
                  fillColor: Colors.white,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 21,
                    color: Adm.muted,
                  ),
                  suffixIcon: _box.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Adm.muted,
                          ),
                          onPressed: () {
                            _box.clear();
                            _apply('');
                          },
                        ),
                ),
              ),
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
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No book categories',
                      emptyBody: _search.isEmpty
                          ? 'Book categories will show here.'
                          : 'No category matches this search.',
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

  Widget _row(Map<String, dynamic> c) {
    final active = asInt(c['status']) == 1;
    final books = asInt(c['books']) ?? 0;
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.collections_bookmark_rounded),
          title: '${c['name']}',
          subtitle: '${c['slug'] ?? ''}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                active ? 'Active' : 'Inactive',
                tone: active ? AdmTone.ok : AdmTone.bad,
              ),
              AdmBadge('No. ${c['sequence']}'),
              AdmBadge('$books ${books == 1 ? 'book' : 'books'}'),
            ],
          ),
          onTap: () => _form(c),
        ),
      ],
    );
  }
}
