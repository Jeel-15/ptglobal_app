import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'book_form_screen.dart';
import 'books_data.dart';

/// The website's Quiz levels page: Active / Inactive tabs, search, the list.
/// Tap a level to see or change it.
class BooksScreen extends ConsumerStatefulWidget {
  const BooksScreen({super.key});

  @override
  ConsumerState<BooksScreen> createState() => _BooksState();
}

class _BooksState extends ConsumerState<BooksScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  BookFilters _f = const BookFilters();
  final _search = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(booksRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(BookFilters f) {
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

  BookLists get _lists =>
      _paged.extra['lists'] as BookLists? ?? const BookLists();
  BookCan get _can => _paged.extra['can'] as BookCan? ?? const BookCan();

  Future<void> _form([Map<String, dynamic>? book]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            BookFormScreen(id: asInt(book?['id']), can: _can, lists: _lists),
      ),
    );
    if (done == true && mounted) unawaited(_paged.reset());
  }

  Future<void> _pick(
    String title,
    List<(String, String)> opts,
    String cur,
    void Function(String) set,
  ) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(title, style: AdmText.title())),
              ListTile(
                title: const Text('All'),
                trailing: cur.isEmpty ? const Icon(Icons.check_rounded) : null,
                onTap: () => Navigator.pop(c, ''),
              ),
              for (final o in opts)
                ListTile(
                  title: Text(o.$2),
                  trailing: cur == o.$1
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(c, o.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (v != null && mounted) set(v);
  }

  Widget _filters() {
    final l = _lists;
    String word(List<Map<String, dynamic>> m, String k) =>
        m.where((e) => e['key'] == k).map((e) => '${e['label']}').join();
    final cats = [for (final c in l.categories) ('${c['id']}', '${c['name']}')];
    final catName = cats
        .where((c) => c.$1 == '${_f.categoryId}')
        .map((c) => c.$2)
        .firstOrNull;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          ActionChip(
            avatar: const Icon(Icons.collections_bookmark_rounded, size: 18),
            label: Text(catName ?? 'Category'),
            onPressed: () => _pick(
              'Category',
              cats,
              _f.categoryId == null ? '' : '${_f.categoryId}',
              (v) =>
                  _apply(_f.copy(categoryId: v.isEmpty ? null : int.parse(v))),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.flag_rounded, size: 18),
            label: Text(
              _f.status.isEmpty ? 'Status' : word(l.statuses, _f.status),
            ),
            onPressed: () => _pick(
              'Status',
              [for (final s in l.statuses) ('${s['key']}', '${s['label']}')],
              _f.status,
              (v) => _apply(_f.copy(status: v)),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.payments_rounded, size: 18),
            label: Text(
              _f.fee.isEmpty ? 'Free / Paid' : word(l.feeTypes, _f.fee),
            ),
            onPressed: () => _pick(
              'Free or paid',
              [for (final s in l.feeTypes) ('${s['key']}', '${s['label']}')],
              _f.fee,
              (v) => _apply(_f.copy(fee: v)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          AdmHero(
            title: 'Books',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add book',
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
                  hintText: 'Search title, author or publisher',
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
          _filters(),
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
                      emptyTitle: 'No books',
                      emptyBody: _f.search.isEmpty && !_f.any
                          ? 'Books will show here.'
                          : 'No book matches this filter or search.',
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

  Widget _row(Map<String, dynamic> b) {
    final published = asStr(b['status']) == 'published';
    final url = asStr(b['cover_url']);
    const fallback = AdmIconTile(Icons.menu_book_rounded);
    final paid = asBool(b['is_paid']);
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
                    height: 56,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  ),
                ),
          title: '${b['title']}',
          subtitle: '${b['category'] ?? '—'}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                '${b['status_label']}',
                tone: published ? AdmTone.ok : AdmTone.neutral,
              ),
              AdmBadge('${b['fee']}', tone: paid ? AdmTone.warn : AdmTone.info),
              AdmBadge('${b['purchases']} bought'),
            ],
          ),
          onTap: () => _form(b),
        ),
      ],
    );
  }
}
