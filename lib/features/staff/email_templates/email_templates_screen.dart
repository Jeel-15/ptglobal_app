import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'email_template_form_screen.dart';
import 'email_templates_data.dart';

/// The website's Email templates page: the mail sent for each event, with its
/// subject and status. Search on name, code and subject.
class EmailTemplatesScreen extends ConsumerStatefulWidget {
  const EmailTemplatesScreen({super.key});

  @override
  ConsumerState<EmailTemplatesScreen> createState() => _EmailTemplatesState();
}

class _EmailTemplatesState extends ConsumerState<EmailTemplatesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(emailTemplatesRepoProvider).list(_search, page),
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

  EmailTemplateCan get _can =>
      _paged.extra['can'] as EmailTemplateCan? ?? const EmailTemplateCan();

  Future<void> _form([int? id]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EmailTemplateFormScreen(id: id, can: _can),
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
            title: 'Email templates',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add email template',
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
                  hintText: 'Search name, code or subject',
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
                      emptyTitle: 'No email templates',
                      emptyBody: _search.isEmpty
                          ? 'Email templates will show here.'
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
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.mail_rounded),
          title: '${t['name']}',
          subtitle: '${t['subject']}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                active ? 'Active' : 'Inactive',
                tone: active ? AdmTone.ok : AdmTone.bad,
              ),
              AdmBadge('${t['code']}'),
              if ('${t['trigger_label']}' != '${t['code']}')
                AdmBadge('${t['trigger_label']}', tone: AdmTone.info),
            ],
          ),
          onTap: () => _form(asInt(t['id'])),
        ),
      ],
    );
  }
}
