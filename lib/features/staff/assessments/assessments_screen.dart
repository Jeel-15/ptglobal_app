import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'assessment_form_screen.dart';
import 'assessment_manage_screen.dart';
import 'assessments_data.dart';

/// The website's Assessments page: newest first, with Published / Draft tabs,
/// a Type filter and search. A row opens Manage (chapters, questions,
/// materials, publish); Edit and Delete follow the permission.
class AssessmentsScreen extends ConsumerStatefulWidget {
  const AssessmentsScreen({super.key});

  @override
  ConsumerState<AssessmentsScreen> createState() => _AssessmentsState();
}

class _AssessmentsState extends ConsumerState<AssessmentsScreen> {
  static const _tabs = [
    ('', 'All'),
    ('published', 'Published'),
    ('draft', 'Draft'),
  ];
  late final Paged<Map<String, dynamic>> _paged;
  AssessmentFilters _f = const AssessmentFilters();
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(assessmentsRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _box.dispose();
    super.dispose();
  }

  void _apply(AssessmentFilters f) {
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

  AssessmentCan get _can =>
      _paged.extra['can'] as AssessmentCan? ?? const AssessmentCan();
  Map<String, dynamic> get _counts => asMap(_paged.extra['counts']);

  Future<void> _pickType() async {
    final types = asMapList(_paged.extra['types']);
    final v = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text('Type', style: AdmText.title())),
            ListTile(
              title: const Text('All'),
              trailing: _f.typeId == null
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(c, 0),
            ),
            for (final t in types)
              ListTile(
                title: Text('${t['name']}'),
                trailing: _f.typeId == asInt(t['id'])
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, asInt(t['id'])),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _apply(_f.copy(typeId: v == 0 ? null : v));
  }

  Future<void> _add() async {
    final id = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const AssessmentFormScreen()),
    );
    if (!mounted) return;
    unawaited(_paged.reset());
    // As on the website, a new assessment opens its Manage page.
    if (id != null) await _manage(id);
  }

  Future<void> _manage(int id) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => AssessmentManageScreen(id: id)),
    );
    if (mounted) unawaited(_paged.reset());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) {
      final types = asMapList(_paged.extra['types']);
      final typeWord = types
          .where((t) => asInt(t['id']) == _f.typeId)
          .map((t) => '${t['name']}')
          .firstOrNull;
      return Scaffold(
        body: Column(
          children: [
            AdmHero(
              title: 'Assessments',
              subtitle: _paged.extra.isEmpty
                  ? 'Loading…'
                  : '${asInt(_counts['all']) ?? 0} in total',
              actions: [
                if (_can.add)
                  IconButton(
                    tooltip: 'Add assessment',
                    icon: const Icon(Icons.add_rounded),
                    onPressed: _add,
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: TextField(
                  controller: _box,
                  textInputAction: TextInputAction.search,
                  onChanged: _typed,
                  onSubmitted: (v) => _apply(_f.copy(search: v.trim())),
                  style: AdmText.body(),
                  decoration: InputDecoration(
                    hintText: 'Search title or code',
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
                      t.$1 == 'published' ? AdmTone.ok : AdmTone.neutral,
                    ),
                ],
                selected: _tabs
                    .indexWhere((t) => t.$1 == _f.status)
                    .clamp(0, 9),
                onPick: (i) => _apply(_f.copy(status: _tabs[i].$1)),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: ActionChip(
                  avatar: const Icon(Icons.category_rounded, size: 18),
                  label: Text(typeWord ?? 'Type'),
                  onPressed: types.isEmpty ? null : _pickType,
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
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                        sliver: SliverList.separated(
                          itemCount: _paged.items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) => _row(_paged.items[i]),
                        ),
                      ),
                      PagedFooter(
                        paged: _paged,
                        emptyTitle: 'No assessments',
                        emptyBody:
                            _f.search.isEmpty &&
                                _f.status.isEmpty &&
                                _f.typeId == null
                            ? 'Assessments will show here.'
                            : 'No assessment matches this.',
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

  Widget _row(Map<String, dynamic> a) {
    final published = asBool(a['published']);
    final seq = asInt(a['sequence_no']);
    final type = '${a['type'] ?? '—'}${seq == null ? '' : ' #$seq'}';
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.fact_check_rounded),
          title: '${a['title']}',
          subtitle: [
            type,
            '${a['academic']}',
          ].where((s) => s.isNotEmpty).join(' · '),
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                published ? 'Published' : 'Draft',
                tone: published ? AdmTone.ok : AdmTone.neutral,
              ),
              AdmBadge('${a['chapters']} ch · ${a['questions']} Q'),
              if ((asStr(a['code']) ?? '').isNotEmpty) AdmBadge('${a['code']}'),
            ],
          ),
          onTap: () => _manage(asInt(a['id']) ?? 0),
        ),
      ],
    );
  }
}
