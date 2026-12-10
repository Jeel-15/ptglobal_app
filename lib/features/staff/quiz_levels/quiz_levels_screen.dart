import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import '../ui/csv_import_screen.dart';
import 'quiz_level_form_screen.dart';
import 'quiz_levels_data.dart';

/// The website's Quiz levels page: Active / Inactive tabs, search, the list.
/// Tap a level to see or change it.
class QuizLevelsScreen extends ConsumerStatefulWidget {
  const QuizLevelsScreen({super.key});

  @override
  ConsumerState<QuizLevelsScreen> createState() => _LevelsState();
}

class _LevelsState extends ConsumerState<QuizLevelsScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  LevelFilters _f = const LevelFilters();
  final _search = TextEditingController();
  Timer? _typing;

  static const _tabs = [('', 'All'), ('1', 'Active'), ('0', 'Inactive')];

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(quizLevelsRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(LevelFilters f) {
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
  LevelCan get _can => _paged.extra['can'] as LevelCan? ?? const LevelCan();

  Future<void> _form([Map<String, dynamic>? level]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => QuizLevelFormScreen(
          level: level,
          can: _can,
          certificates: asMapList(_paged.extra['certificates']),
          scopes: asMapList(_paged.extra['top_n_scopes']),
        ),
      ),
    );
    if (done == true && mounted) unawaited(_paged.reset());
  }

  Future<void> _import() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CsvImportScreen(
          title: 'Import quiz levels',
          subtitle: 'Add many levels at once',
          sampleUrl: asStr(_paged.extra['sample_url']),
          maxMb: 2,
          upload: ref.read(quizLevelsRepoProvider).import,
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
            title: 'Quiz levels',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_counts['all']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add quiz level',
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
                      emptyTitle: 'No quiz levels',
                      emptyBody: _f.search.isEmpty && _f.status.isEmpty
                          ? 'Quiz levels will show here.'
                          : 'No level matches this tab or search.',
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

  Widget _row(Map<String, dynamic> l) {
    final active = asInt(l['status']) == 1;
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.stairs_rounded),
          title: '${l['name']}',
          subtitle: '${l['code']} · Level ${l['sequence']}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                active ? 'Active' : 'Inactive',
                tone: active ? AdmTone.ok : AdmTone.bad,
              ),
              AdmBadge('Pass ${_pct(l['pass_percent'])}%'),
              AdmBadge('${l['certificate']}'),
              if ((asStr(l['top_n_label']) ?? '—') != '—')
                AdmBadge('${l['top_n_label']}'),
            ],
          ),
          onTap: () => _form(l),
        ),
      ],
    );
  }

  static String _pct(Object? v) {
    final n = (v as num?)?.toDouble() ?? 0;
    return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
  }
}
