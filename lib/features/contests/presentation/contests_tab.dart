import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/pip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pip_refresh.dart';
import '../../../core/theme.dart';
import '../../../core/ui.dart';
import '../../../core/widgets.dart';
import '../data/contest_repository.dart';
import 'contest_card.dart';
import 'contest_detail_screen.dart';

/// Every contest, with search and filters.
class AllContestsScreen extends StatelessWidget {
  const AllContestsScreen({super.key, this.search = false});
  final bool search;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    body: ContestsTab(search: search),
  );
}

/// Contest browser: search (debounced), type filter, infinite scroll.
/// Perf: SliverList.builder (only visible rows exist), 12 rows per request,
/// superseded searches are cancelled, page 1 comes from disk cache first.
class ContestsTab extends ConsumerStatefulWidget {
  const ContestsTab({super.key, this.search = false});

  /// Open the keyboard in the search box.
  final bool search;

  @override
  ConsumerState<ContestsTab> createState() => _ContestsTabState();
}

class _ContestsTabState extends ConsumerState<ContestsTab> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;

  static const _types = [
    (null, 'All'),
    ('quiz', 'Quiz'),
    ('essay', 'Essay'),
    ('painting', 'Painting'),
    ('art', 'Art'),
  ];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 700) {
        ref.read(contestListProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 380),
      () => ref.read(contestListProvider.notifier).setQuery(v),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(contestListProvider);
    final n = ref.read(contestListProvider.notifier);
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
            child: Row(
              children: [
                const BackButton(color: Ptg.navy),
                Expanded(
                  child: Text(
                    'All contests',
                    style: PtgText.display(24, weight: 700),
                  ),
                ),
                Pressable(
                  onTap: () => _filters(s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: s.activeFilters > 0 ? Ptg.navy : Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: s.activeFilters > 0 ? Ptg.navy : Ptg.line,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: s.activeFilters > 0 ? Colors.white : Ptg.navy,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s.activeFilters > 0
                              ? 'Filters · ${s.activeFilters}'
                              : 'Filters',
                          style: PtgText.body(
                            13.5,
                            weight: 850,
                            color: s.activeFilters > 0
                                ? Colors.white
                                : Ptg.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: TextField(
              controller: _search,
              autofocus: widget.search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              style: PtgText.body(16, weight: 700),
              decoration: InputDecoration(
                hintText: 'Search contests',
                hintStyle: PtgText.body(16, color: Ptg.muted),
                prefixIcon: const Icon(Icons.search_rounded, color: Ptg.muted),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded, color: Ptg.muted),
                        onPressed: () {
                          _search.clear();
                          _onSearch('');
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Ptg.line, width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Ptg.teal, width: 2),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 58,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              itemCount: _types.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final (value, label) = _types[i];
                final on = s.type == value;
                return Pressable(
                  onTap: () {
                    Haptics.tap();
                    n.setType(value);
                  },
                  child: AnimatedContainer(
                    duration: Ptg.fast,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? Ptg.navy : Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: on ? Ptg.navy : Ptg.line,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      label,
                      style: PtgText.body(
                        14,
                        weight: 800,
                        color: on ? Colors.white : Ptg.navy,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(child: _body(s, n)),
        ],
      ),
    );
  }

  Widget _body(ContestListState s, ContestListNotifier n) {
    if (s.loading) {
      return Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          children: [
            for (var i = 0; i < 5; i++) ...[
              const ContestCardSkeleton(),
              const SizedBox(height: 14),
            ],
          ],
        ),
      );
    }
    if (s.error != null && s.items.isEmpty) {
      return StateMessage.error(s.error!, onRetry: n.refresh);
    }
    if (s.items.isEmpty) {
      return StateMessage(
        title: s.isFiltered ? 'No matches' : 'No contests yet',
        body: s.isFiltered
            ? 'Try a different search or filter.'
            : 'New contests will show up here as soon as they open.',
        mood: PipMood.shy,
      );
    }
    return PipRefresh(
      loadingText: 'Looking for new contests…',
      failed: () => ref.read(contestListProvider).error != null,
      onRefresh: n.refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (s.error != null)
            SliverToBoxAdapter(
              child: StaleBanner(
                text: 'Showing saved contests',
                onRetry: n.refresh,
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            sliver: SliverList.separated(
              itemCount: s.items.length + (s.hasMore ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, i) {
                if (i >= s.items.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Ptg.teal,
                        ),
                      ),
                    ),
                  );
                }
                final c = s.items[i];
                return ContestCard(
                  c: c,
                  onTap: () => Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) => ContestDetailScreen(summary: c),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

extension _FilterSheet on _ContestsTabState {
  Future<void> _filters(ContestListState s) async {
    String? audience = s.audience;
    String? fee = s.fee;
    var sort = s.sort;
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          Widget group(
            String title,
            List<(String?, String)> opts,
            String? value,
            void Function(String?) pick,
          ) => Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: PtgText.body(13, color: Ptg.muted, weight: 850),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final o in opts)
                      ChoiceChip(
                        label: Text(o.$2),
                        selected: value == o.$1,
                        onSelected: (_) => set(() => pick(o.$1)),
                        selectedColor: Ptg.tintTeal,
                        labelStyle: PtgText.body(14, weight: 800),
                        side: BorderSide(
                          color: value == o.$1 ? Ptg.teal : Ptg.line,
                          width: 1.5,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Filters', style: PtgText.display(22, weight: 700)),
                  const SizedBox(height: 16),
                  group(
                    'Who is it for',
                    const [
                      (null, 'All'),
                      ('school', 'School'),
                      ('college', 'College'),
                      ('both', 'Both'),
                    ],
                    audience,
                    (v) => audience = v,
                  ),
                  group(
                    'Fee',
                    const [(null, 'Any'), ('free', 'Free'), ('paid', 'Paid')],
                    fee,
                    (v) => fee = v,
                  ),
                  group(
                    'Sort by',
                    const [('new', 'Newly published'), ('name', 'Name')],
                    sort,
                    (v) => sort = v ?? 'new',
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: ChunkyButton.secondary(
                          label: 'Reset',
                          height: 50,
                          onPressed: () => set(() {
                            audience = null;
                            fee = null;
                            sort = 'new';
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ChunkyButton(
                          label: 'Show results',
                          height: 50,
                          onPressed: () => Navigator.pop(c, true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (applied == true) {
      unawaited(
        ref
            .read(contestListProvider.notifier)
            .setFilters(audience: audience, fee: fee, sort: sort),
      );
    }
  }
}
