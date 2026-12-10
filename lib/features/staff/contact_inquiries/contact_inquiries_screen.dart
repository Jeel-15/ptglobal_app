import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contact_inquiries_data.dart';
import 'contact_inquiry_screen.dart';

/// The website's Contact inquiries page: what visitors wrote on the Contact
/// page, newest first, with Status tabs, a Subject filter and search.
class ContactInquiriesScreen extends ConsumerStatefulWidget {
  const ContactInquiriesScreen({super.key});

  @override
  ConsumerState<ContactInquiriesScreen> createState() => _InquiriesState();
}

class _InquiriesState extends ConsumerState<ContactInquiriesScreen> {
  static const _tabs = [
    ('', 'All'),
    ('new', 'New'),
    ('read', 'Read'),
    ('replied', 'Replied'),
    ('closed', 'Closed'),
  ];
  late final Paged<Map<String, dynamic>> _paged;
  InquiryFilters _f = const InquiryFilters();
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(contactInquiriesRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _box.dispose();
    super.dispose();
  }

  void _apply(InquiryFilters f) {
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

  InquiryCan get _can =>
      _paged.extra['can'] as InquiryCan? ?? const InquiryCan();
  Map<String, dynamic> get _counts => asMap(_paged.extra['counts']);

  Future<void> _pickSubject() async {
    final subjects = asMapList(_paged.extra['subjects']);
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text('Subject', style: AdmText.title())),
            ListTile(
              title: const Text('All'),
              trailing: _f.subject.isEmpty
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(c, ''),
            ),
            for (final s in subjects)
              ListTile(
                title: Text('${s['label']}'),
                trailing: _f.subject == s['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${s['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _apply(_f.copy(subject: v));
  }

  Future<void> _open(int id) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContactInquiryScreen(id: id, can: _can),
      ),
    );
    // Opening a New one marks it Read, so the list is always fetched again.
    if (mounted) unawaited(_paged.reset());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _paged,
      builder: (context, _) {
        final subjects = asMapList(_paged.extra['subjects']);
        final subjectWord = subjects
            .where((s) => s['key'] == _f.subject)
            .map((s) => '${s['label']}')
            .firstOrNull;
        return Scaffold(
          body: Column(
            children: [
              AdmHero(
                title: 'Contact inquiries',
                subtitle: _paged.extra.isEmpty
                    ? 'Loading…'
                    : '${asInt(_counts['all']) ?? 0} in total',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: TextField(
                    controller: _box,
                    textInputAction: TextInputAction.search,
                    onChanged: _typed,
                    onSubmitted: (v) => _apply(_f.copy(search: v.trim())),
                    style: AdmText.body(),
                    decoration: InputDecoration(
                      hintText: 'Search name, email, phone or message',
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
                        t.$1 == 'new' ? AdmTone.warn : AdmTone.neutral,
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
                    avatar: const Icon(Icons.label_rounded, size: 18),
                    label: Text(subjectWord ?? 'Subject'),
                    onPressed: subjects.isEmpty ? null : _pickSubject,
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
                          emptyTitle: 'No inquiries',
                          emptyBody:
                              _f.search.isEmpty &&
                                  _f.status.isEmpty &&
                                  _f.subject.isEmpty
                              ? 'Contact page messages will show here.'
                              : 'No inquiry matches this.',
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
  }

  Widget _row(Map<String, dynamic> i) {
    final status = '${i['status']}';
    final tone = switch (status) {
      'new' => AdmTone.warn,
      'replied' => AdmTone.ok,
      'closed' => AdmTone.neutral,
      _ => AdmTone.info,
    };
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.mark_email_unread_rounded),
          title: '${i['name']}',
          subtitle: '${i['preview']}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge('${i['status_label']}', tone: tone),
              AdmBadge('${i['subject_label']}'),
              AdmBadge('${i['created_at']}'),
            ],
          ),
          onTap: () => _open(asInt(i['id']) ?? 0),
        ),
      ],
    );
  }
}
