import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'art_inquiries_data.dart';

/// The website's Art inquiries inbox: people who asked to buy a painting from
/// the gallery. Read-only, and Delete for a role that may delete contests
/// (the website keeps this page under the contest permissions).
class ArtInquiriesScreen extends ConsumerStatefulWidget {
  const ArtInquiriesScreen({super.key});

  @override
  ConsumerState<ArtInquiriesScreen> createState() => _ArtInquiriesState();
}

class _ArtInquiriesState extends ConsumerState<ArtInquiriesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(artInquiriesRepoProvider).list(_search, page),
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

  bool get _canDelete => asBool(_paged.extra['can_delete']);

  Future<void> _delete(Map<String, dynamic> i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this inquiry?'),
        content: Text('The message from ${i['name']} is removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final m = await ref
          .read(artInquiriesRepoProvider)
          .delete(asInt(i['id']) ?? 0);
      if (!mounted) return;
      showToast(context, m);
      unawaited(_paged.reset());
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          AdmHero(
            title: 'Art inquiries',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} in total',
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: _box,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                onSubmitted: (v) => _apply(v.trim()),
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
                      emptyTitle: 'No art inquiries',
                      emptyBody: _search.isEmpty
                          ? 'Requests to buy a painting will show here.'
                          : 'No inquiry matches this search.',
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

  Widget _row(Map<String, dynamic> i) {
    final phone = asStr(i['phone']) ?? '';
    final email = asStr(i['email']) ?? '';
    final message = asStr(i['message']) ?? '';
    final contest = asStr(i['contest']);
    return AdmPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i['name']}', style: AdmText.title()),
                  const SizedBox(height: 2),
                  Text(
                    [email, phone].where((s) => s.isNotEmpty).join(' · '),
                    style: AdmText.small(),
                  ),
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(message, style: AdmText.body()),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (contest != null)
                        AdmBadge(
                          '$contest ${i['contest_code'] ?? ''}'.trim(),
                          tone: AdmTone.info,
                        ),
                      AdmBadge('${i['created_at']}'),
                    ],
                  ),
                ],
              ),
            ),
            if (phone.isNotEmpty)
              IconButton(
                tooltip: 'Call',
                icon: const Icon(Icons.call_rounded),
                onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
              ),
            if (email.isNotEmpty)
              IconButton(
                tooltip: 'Email',
                icon: const Icon(Icons.mail_rounded),
                onPressed: () => launchUrl(Uri(scheme: 'mailto', path: email)),
              ),
            if (_canDelete)
              IconButton(
                tooltip: 'Delete inquiry',
                icon: const Icon(Icons.delete_outline_rounded),
                color: Adm.bad,
                onPressed: () => _delete(i),
              ),
          ],
        ),
      ],
    );
  }
}
