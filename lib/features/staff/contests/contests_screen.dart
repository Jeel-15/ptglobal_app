import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contest_detail_screen.dart';
import 'contest_form_screen.dart';
import 'contests_data.dart';

/// The website's Contests page: status tabs with counts, search, the list.
class ContestsScreen extends ConsumerStatefulWidget {
  const ContestsScreen({super.key});

  @override
  ConsumerState<ContestsScreen> createState() => _ContestsState();
}

class _ContestsState extends ConsumerState<ContestsScreen> {
  late final Paged<ContestRow> _paged;
  ContestFilters _f = const ContestFilters();
  final _search = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<ContestRow>(
      (page) => ref.read(contestsRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(ContestFilters f) {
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

  ContestCounts get _counts =>
      _paged.extra['counts'] as ContestCounts? ?? const ContestCounts();

  List<(String, String)> get _statuses =>
      (_paged.extra['statuses'] as List<(String, String)>?) ?? const [];

  Future<void> _open(ContestRow r) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ContestDetailScreen(id: r.id)),
    );
    // Its status may have changed, or it may be gone.
    if (mounted) unawaited(_paged.reset());
  }

  ContestCan get _can =>
      _paged.extra['can'] as ContestCan? ?? const ContestCan();

  Future<void> _add() async {
    final done = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const ContestFormScreen()));
    if (done == true && mounted) unawaited(_paged.reset());
  }

  Widget _header() => AdmHero(
    title: 'Contests',
    actions: [
      if (_can.add)
        IconButton(
          tooltip: 'Add contest',
          icon: const Icon(Icons.add_rounded),
          onPressed: _add,
        ),
    ],
    subtitle: _paged.extra.isEmpty
        ? 'Loading…'
        : '${_counts.of('all')} in total',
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
  );

  static AdmTone _tone(String lifecycle) => switch (lifecycle) {
    'open' => AdmTone.ok,
    'closed' => AdmTone.neutral,
    _ => AdmTone.warn,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) {
      final tabs = <(String, String)>[('', 'All'), ..._statuses];
      return Scaffold(
        body: Column(
          children: [
            _header(),
            Align(
              alignment: Alignment.centerLeft,
              child: AdmTabs(
                tabs: [
                  for (final t in tabs)
                    (
                      t.$1,
                      t.$2,
                      _counts.of(t.$1.isEmpty ? 'all' : t.$1),
                      t.$1.isEmpty ? AdmTone.neutral : _tone(t.$1),
                    ),
                ],
                selected: tabs.indexWhere((t) => t.$1 == _f.status).clamp(0, 9),
                onPick: (i) => _apply(_f.copy(status: tabs[i].$1)),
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
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) => _row(_paged.items[i]),
                        ),
                      ),
                      PagedFooter(
                        paged: _paged,
                        emptyTitle: 'No contests here',
                        emptyBody: _f.search.isEmpty && _f.status.isEmpty
                            ? 'Contests will show here.'
                            : 'No contest matches this tab or search.',
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 40)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _row(ContestRow r) => AdmPanel(
    children: [
      AdmRow(
        leading: const AdmIconTile(Icons.emoji_events_rounded),
        title: r.name,
        subtitle: [
          if ((r.code ?? '').isNotEmpty) r.code!,
          r.typeLabel,
          r.audienceLabel,
        ].where((v) => v.isNotEmpty).join(' · '),
        footer: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            AdmBadge(r.lifecycleLabel, tone: _tone(r.lifecycle)),
            AdmBadge(r.feeLabel),
            if (r.window.isNotEmpty && r.window != '—') AdmBadge(r.window),
          ],
        ),
        onTap: () => _open(r),
      ),
    ],
  );
}
