import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'question_bank_data.dart';
import 'question_detail_screen.dart';
import 'question_form_screen.dart';
import '../ui/csv_import_screen.dart';
import '../../../core/util/plural.dart';

/// The website's Question bank page: status tabs with counts, search, type and
/// track filters, and the list.
class QuestionBankScreen extends ConsumerStatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  ConsumerState<QuestionBankScreen> createState() => _BankState();
}

class _BankState extends ConsumerState<QuestionBankScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  QuestionFilters _f = const QuestionFilters();
  final _search = TextEditingController();
  Timer? _typing;

  static const _statuses = [
    ('', 'All'),
    ('draft', 'Draft'),
    ('review', 'Review'),
    ('approved', 'Approved'),
    ('published', 'Published'),
  ];

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(questionBankRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(QuestionFilters f) {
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
  QuestionCan get _can =>
      _paged.extra['can'] as QuestionCan? ?? const QuestionCan();

  Future<void> _open(Map<String, dynamic> r) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuestionDetailScreen(id: asInt(r['id']) ?? 0),
      ),
    );
    if (mounted) unawaited(_paged.reset());
  }

  Future<void> _add() async {
    final done = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const QuestionFormScreen()));
    if (done == true && mounted) unawaited(_paged.reset());
  }

  Future<void> _import() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CsvImportScreen(
          title: 'Import questions',
          subtitle: 'Add many questions at once',
          sampleUrl: asStr(_paged.extra['sample_url']),
          upload: ref.read(questionBankRepoProvider).import,
        ),
      ),
    );
    if (mounted) unawaited(_paged.reset());
  }

  Future<void> _pick(
    String title,
    List<Map<String, dynamic>> opts,
    String current,
    void Function(String) set,
  ) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(title, style: AdmText.title())),
            ListTile(
              title: const Text('Any'),
              trailing: current.isEmpty
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(c, ''),
            ),
            for (final o in opts)
              ListTile(
                title: Text('${o['label']}'),
                trailing: current == o['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${o['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) set(v);
  }

  static AdmTone _tone(String status) => switch (status) {
    'published' => AdmTone.ok,
    'approved' => AdmTone.info,
    'review' => AdmTone.warn,
    _ => AdmTone.neutral,
  };

  Widget _header() => AdmHero(
    title: 'Question bank',
    subtitle: _paged.extra.isEmpty
        ? 'Loading…'
        : '${asInt(_counts['all']) ?? 0} in total',
    actions: [
      if (_can.add)
        IconButton(
          tooltip: 'Add question',
          icon: const Icon(Icons.add_rounded),
          onPressed: _add,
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
          hintText: 'Search code or question',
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

  Widget _filters() {
    final o = ref.watch(questionOptionsProvider).value ?? const {};
    final types = asMapList(o['types']);
    final tracks = asMapList(o['tracks']);
    String word(List<Map<String, dynamic>> l, String k) =>
        l.where((e) => e['key'] == k).map((e) => '${e['label']}').join();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          ActionChip(
            avatar: const Icon(Icons.category_rounded, size: 18),
            label: Text(_f.type.isEmpty ? 'Type' : word(types, _f.type)),
            onPressed: () => _pick(
              'Question type',
              types,
              _f.type,
              (v) => _apply(_f.copy(type: v)),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.school_rounded, size: 18),
            label: Text(
              _f.track.isEmpty ? 'School / College' : word(tracks, _f.track),
            ),
            onPressed: () => _pick(
              'School or college',
              tracks,
              _f.track,
              (v) => _apply(_f.copy(track: v)),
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
          _header(),
          Align(
            alignment: Alignment.centerLeft,
            child: AdmTabs(
              tabs: [
                for (final t in _statuses)
                  (
                    t.$1,
                    t.$2,
                    asInt(_counts[t.$1.isEmpty ? 'all' : t.$1]) ?? 0,
                    t.$1.isEmpty ? AdmTone.neutral : _tone(t.$1),
                  ),
              ],
              selected: _statuses
                  .indexWhere((t) => t.$1 == _f.status)
                  .clamp(0, 9),
              onPick: (i) => _apply(_f.copy(status: _statuses[i].$1)),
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
                      emptyTitle: 'No questions here',
                      emptyBody:
                          _f.search.isEmpty && !_f.any && _f.status.isEmpty
                          ? 'Questions will show here.'
                          : 'No question matches this tab, filter or search.',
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

  Widget _row(Map<String, dynamic> r) => AdmPanel(
    children: [
      AdmRow(
        leading: const AdmIconTile(Icons.help_center_rounded),
        title: '${r['text']}'.isEmpty ? '${r['code']}' : '${r['text']}',
        subtitle: [
          '${r['code']}',
          if ((asStr(r['scope']) ?? '—') != '—') '${r['scope']}',
        ].join(' · '),
        footer: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            AdmBadge('${r['status_label']}', tone: _tone('${r['status']}')),
            AdmBadge('${r['type_label']}'),
            AdmBadge('${r['track_label']}'),
            AdmBadge(plural(r['marks'], 'mark')),
          ],
        ),
        onTap: () => _open(r),
      ),
    ],
  );
}
