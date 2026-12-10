import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import '../ui/csv_import_screen.dart';
import 'contest_category_form_screen.dart';
import 'contest_categories_data.dart';

/// The website's Quiz levels page: Active / Inactive tabs, search, the list.
/// Tap a level to see or change it.
class ContestCategoriesScreen extends ConsumerStatefulWidget {
  const ContestCategoriesScreen({super.key});

  @override
  ConsumerState<ContestCategoriesScreen> createState() => _CategoriesState();
}

class _CategoriesState extends ConsumerState<ContestCategoriesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  CategoryFilters _f = const CategoryFilters();
  final _search = TextEditingController();
  Timer? _typing;

  static const _tabs = [('', 'All'), ('1', 'Active'), ('0', 'Inactive')];

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(contestCategoriesRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(CategoryFilters f) {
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
  CategoryCan get _can =>
      _paged.extra['can'] as CategoryCan? ?? const CategoryCan();

  Future<void> _form([Map<String, dynamic>? level]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContestCategoryFormScreen(category: level, can: _can),
      ),
    );
    if (done == true && mounted) unawaited(_paged.reset());
  }

  Future<void> _import() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CsvImportScreen(
          title: 'Import contest categories',
          subtitle: 'Add many categories at once',
          sampleUrl: asStr(_paged.extra['sample_url']),
          maxMb: 2,
          upload: ref.read(contestCategoriesRepoProvider).import,
        ),
      ),
    );
    if (mounted) unawaited(_paged.reset());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          AdmHero(
            title: 'Contest categories',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_counts['all']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add contest category',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: _form,
                ),
              if (_can.import)
                IconButton(
                  tooltip: 'Import CSV',
                  icon: const Icon(Icons.upload_file_rounded),
                  onPressed: _import,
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
                  hintText: 'Search name or code',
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
                    t.$1 == '1'
                        ? AdmTone.ok
                        : t.$1 == '0'
                        ? AdmTone.bad
                        : AdmTone.neutral,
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
                      emptyTitle: 'No contest categories',
                      emptyBody: _f.search.isEmpty && _f.status.isEmpty
                          ? 'Contest categories will show here.'
                          : 'No category matches this tab or search.',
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
    final grades = asStr(c['grades_label']) ?? '';
    final levels = asStr(c['levels_label']) ?? '';
    final who = [
      if (grades.isNotEmpty && grades != '—') grades,
      if (levels.isNotEmpty) levels,
    ].join(' · ');
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.category_rounded),
          title: '${c['name']}',
          subtitle: '${c['code']} · No. ${c['sequence']}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                active ? 'Active' : 'Inactive',
                tone: active ? AdmTone.ok : AdmTone.bad,
              ),
              AdmBadge('${c['audience_label']}'),
              if (who.isNotEmpty) AdmBadge(who),
            ],
          ),
          onTap: () => _form(c),
        ),
      ],
    );
  }
}
