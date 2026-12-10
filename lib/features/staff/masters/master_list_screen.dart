import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'masters_data.dart';

/// One master as a read-only list: name, code, where it belongs (country,
/// board …), Active / Inactive and, for those the website approves, its
/// approval. Search and an Active / Inactive filter, like the website.
class MasterListScreen extends ConsumerStatefulWidget {
  const MasterListScreen({
    super.key,
    required this.keyName,
    required this.label,
  });
  final String keyName;
  final String label;

  @override
  ConsumerState<MasterListScreen> createState() => _MasterListState();
}

class _MasterListState extends ConsumerState<MasterListScreen> {
  static const _tabs = [('', 'All'), ('1', 'Active'), ('0', 'Inactive')];
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  String _status = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref
          .read(mastersRepoProvider)
          .list(widget.keyName, _search, _status, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _box.dispose();
    super.dispose();
  }

  void _apply({String? search, String? status}) {
    _typing?.cancel();
    setState(() {
      _search = search ?? _search;
      _status = status ?? _status;
    });
    _paged.reset();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _search) _apply(search: v.trim());
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) {
      final hasStatus = asBool(_paged.extra['has_status']);
      return Scaffold(
        body: Column(
          children: [
            AdmHero(
              title: widget.label,
              subtitle: _paged.extra.isEmpty
                  ? 'Loading…'
                  : '${asInt(_paged.extra['total']) ?? 0} in total',
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: TextField(
                  controller: _box,
                  textInputAction: TextInputAction.search,
                  onChanged: _typed,
                  onSubmitted: (v) => _apply(search: v.trim()),
                  style: AdmText.body(),
                  decoration: InputDecoration(
                    hintText: 'Search',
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
                              _apply(search: '');
                            },
                          ),
                  ),
                ),
              ),
            ),
            if (hasStatus)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final t in _tabs)
                        ChoiceChip(
                          label: Text(t.$2),
                          selected: _status == t.$1,
                          onSelected: (_) => _apply(status: t.$1),
                        ),
                    ],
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
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) => _row(_paged.items[i]),
                        ),
                      ),
                      PagedFooter(
                        paged: _paged,
                        emptyTitle: 'Nothing here',
                        emptyBody: _search.isEmpty && _status.isEmpty
                            ? 'This list is empty.'
                            : 'Nothing matches this.',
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

  Widget _row(Map<String, dynamic> r) {
    final status = asInt(r['status']);
    final approval = asInt(r['approval']);
    final context = [for (final c in r['context'] as List? ?? const []) '$c'];
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.list_alt_rounded),
          title: '${r['title']}',
          subtitle: (asStr(r['code']) ?? '').isEmpty ? null : '${r['code']}',
          showChevron: false,
          footer: (status == null && approval == null && context.isEmpty)
              ? null
              : Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (status != null)
                      AdmBadge(
                        status == 1 ? 'Active' : 'Inactive',
                        tone: status == 1 ? AdmTone.ok : AdmTone.bad,
                      ),
                    if (approval != null && approval != 1)
                      AdmBadge(
                        approval == 0 ? 'Pending' : 'Rejected',
                        tone: approval == 0 ? AdmTone.warn : AdmTone.bad,
                      ),
                    for (final c in context) AdmBadge(c),
                  ],
                ),
        ),
      ],
    );
  }
}
