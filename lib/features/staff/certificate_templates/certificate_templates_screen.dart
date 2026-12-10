import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'certificate_template_form_screen.dart';
import 'certificate_templates_data.dart';

/// The website's Certificate templates page: newest first, search. The layout
/// designer stays on the website; here a template's name, code, paper, who it is
/// for, default flag and background picture can be seen and changed.
class CertificateTemplatesScreen extends ConsumerStatefulWidget {
  const CertificateTemplatesScreen({super.key});

  @override
  ConsumerState<CertificateTemplatesScreen> createState() => _TemplatesState();
}

class _TemplatesState extends ConsumerState<CertificateTemplatesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(certificateTemplatesRepoProvider).list(_search, page),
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

  TemplateCan get _can =>
      _paged.extra['can'] as TemplateCan? ?? const TemplateCan();
  List<Map<String, dynamic>> get _orientations =>
      asMapList(_paged.extra['orientations']);
  List<Map<String, dynamic>> get _holders => asMapList(_paged.extra['holders']);

  Future<void> _form([Map<String, dynamic>? template]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CertificateTemplateFormScreen(
          template: template,
          can: _can,
          orientations: _orientations,
          holders: _holders,
        ),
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
            title: 'Certificate templates',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add certificate template',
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
                  hintText: 'Search name or code',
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
                      emptyTitle: 'No certificate templates',
                      emptyBody: _search.isEmpty
                          ? 'Certificate templates will show here.'
                          : 'No template matches this search.',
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

  Widget _row(Map<String, dynamic> t) {
    final active = asInt(t['status']) == 1;
    final url = asStr(t['background_url']);
    return AdmPanel(
      children: [
        AdmRow(
          leading: url == null
              ? const AdmIconTile(Icons.workspace_premium_rounded)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    url,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const AdmIconTile(Icons.workspace_premium_rounded),
                  ),
                ),
          title: '${t['name']}',
          subtitle: '${t['code']}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                active ? 'Active' : 'Inactive',
                tone: active ? AdmTone.ok : AdmTone.bad,
              ),
              if (asBool(t['is_default']))
                const AdmBadge('Default', tone: AdmTone.info),
              AdmBadge('${t['holder_label']}'),
              AdmBadge('${t['orientation_label']}'),
            ],
          ),
          onTap: () => _form(t),
        ),
      ],
    );
  }
}
