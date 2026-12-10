import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'books_data.dart';

/// The website's book Info page: who bought the book, with a search on the buyer.
class BookPurchasesScreen extends ConsumerStatefulWidget {
  const BookPurchasesScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<BookPurchasesScreen> createState() => _State();
}

class _State extends ConsumerState<BookPurchasesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(booksRepoProvider).purchases(widget.id, _search, page),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) {
      final stats = asMap(_paged.extra['stats']);
      return Scaffold(
        body: Column(
          children: [
            AdmHero(
              title: 'Purchases',
              subtitle: _paged.extra.isEmpty
                  ? 'Loading…'
                  : '${asStr(asMap(_paged.extra['book'])['title'])} · ${stats['paid'] ?? 0} paid, ${stats['pending'] ?? 0} pending',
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
                  onSubmitted: (v) => _apply(v.trim()),
                  style: AdmText.body(),
                  decoration: InputDecoration(
                    hintText: 'Search name, email or phone',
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
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) => _row(_paged.items[i]),
                        ),
                      ),
                      PagedFooter(
                        paged: _paged,
                        emptyTitle: 'No purchases',
                        emptyBody: _search.isEmpty
                            ? 'Nobody has bought this book yet.'
                            : 'No buyer matches this search.',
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

  Widget _row(Map<String, dynamic> p) {
    final status = asStr(p['status']) ?? '';
    final tone = switch (status) {
      'paid' => AdmTone.ok,
      'pending_payment' => AdmTone.warn,
      _ => AdmTone.neutral,
    };
    final contact = [
      if ((asStr(p['email']) ?? '').isNotEmpty) '${p['email']}',
      if ((asStr(p['phone']) ?? '').isNotEmpty) '${p['phone']}',
    ].join(' · ');
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.person_rounded),
          title: '${p['buyer']}',
          subtitle: [
            if (contact.isNotEmpty) contact,
            if ((asStr(p['campus']) ?? '').isNotEmpty) '${p['campus']}',
          ].join('\n'),
          showChevron: false,
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                status == 'paid'
                    ? 'Paid'
                    : status == 'pending_payment'
                    ? 'Pending'
                    : status,
                tone: tone,
              ),
              if ((asStr(p['paid_at']) ?? '').isNotEmpty)
                AdmBadge('${p['paid_at']}'),
              if ((asStr(p['method']) ?? '').isNotEmpty)
                AdmBadge('${p['method']}'),
            ],
          ),
        ),
      ],
    );
  }
}
