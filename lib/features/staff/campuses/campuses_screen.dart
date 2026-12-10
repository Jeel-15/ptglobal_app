import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'campus_detail_screen.dart';
import 'campuses_data.dart';

/// The website's Schools / Colleges page: tabs with counts, search, and the
/// campuses this person manages.
class CampusesScreen extends ConsumerStatefulWidget {
  const CampusesScreen({super.key, required this.kind});
  final CampusKind kind;

  @override
  ConsumerState<CampusesScreen> createState() => _CampusesState();
}

class _CampusesState extends ConsumerState<CampusesScreen> {
  static const _tabs = ['all', 'pending', 'approved', 'rejected'];
  static const _labels = ['All', 'Pending', 'Approved', 'Rejected'];

  late final Paged<CampusRow> _paged;
  CampusFilters _f = const CampusFilters();
  final _search = TextEditingController();
  Timer? _typing;

  String get _noun => widget.kind == 'school' ? 'school' : 'college';
  String get _title => widget.kind == 'school' ? 'Schools' : 'Colleges';

  @override
  void initState() {
    super.initState();
    _paged = Paged<CampusRow>(
      (page) => ref.read(campusesRepoProvider).list(widget.kind, _f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(CampusFilters f) {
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

  CampusCounts get _counts =>
      _paged.extra['counts'] as CampusCounts? ?? const CampusCounts();

  Future<void> _open(CampusRow r) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CampusDetailScreen(kind: widget.kind, id: r.id),
      ),
    );
    // It may have been edited there.
    if (mounted) unawaited(_paged.reset());
  }

  Widget _header() => AdmHero(
    title: _title,
    subtitle: _paged.extra.isEmpty
        ? (_paged.error != null ? 'Could not load' : 'Loading…')
        : '${_counts.all} in total',
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onChanged: _typed,
        onSubmitted: (v) => _apply(_f.copy(search: v.trim())),
        style: AdmText.body(),
        decoration: InputDecoration(
          hintText: 'Search name, code, email, phone or city',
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) {
      final counts = _counts;
      const tones = [AdmTone.neutral, AdmTone.warn, AdmTone.ok, AdmTone.bad];
      return Scaffold(
        body: Column(
          children: [
            _header(),
            Align(
              alignment: Alignment.centerLeft,
              child: AdmTabs(
                tabs: [
                  for (var i = 0; i < _tabs.length; i++)
                    (
                      _tabs[i],
                      _labels[i],
                      _paged.extra.isEmpty ? -1 : counts.of(_tabs[i]),
                      tones[i],
                    ),
                ],
                selected: _tabs.indexOf(_f.tab),
                onPick: (i) => _apply(_f.copy(tab: _tabs[i])),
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
                        emptyTitle: 'No ${_noun}s here',
                        emptyBody: _f.search.isEmpty && _f.tab == 'all'
                            ? 'The ${_noun}s you manage will show here.'
                            : 'No $_noun matches this tab or search.',
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 90)),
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

  Widget _row(CampusRow r) {
    final tone = switch (r.approval) {
      1 => AdmTone.ok,
      2 => AdmTone.bad,
      _ => AdmTone.warn,
    };
    return AdmPanel(
      children: [
        AdmRow(
          leading: AdmAvatar(r.name),
          title: r.name,
          subtitle: [
            if ((r.code ?? '').isNotEmpty) r.code!,
            if (r.place.isNotEmpty) r.place,
          ].join(' · '),
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(r.approvalLabel, tone: tone),
              AdmBadge(r.sourceLabel),
              if (!r.active) const AdmBadge('Inactive'),
            ],
          ),
          onTap: () => _open(r),
        ),
      ],
    );
  }
}
