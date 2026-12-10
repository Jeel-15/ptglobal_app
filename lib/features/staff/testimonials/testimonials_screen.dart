import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'testimonial_form_screen.dart';
import 'testimonials_data.dart';

/// The website's Testimonials page: quote cards and image / video cards in the
/// website's order, with a Quote / Media filter and search.
class TestimonialsScreen extends ConsumerStatefulWidget {
  const TestimonialsScreen({super.key});

  @override
  ConsumerState<TestimonialsScreen> createState() => _TestimonialsState();
}

class _TestimonialsState extends ConsumerState<TestimonialsScreen> {
  static const _tabs = [
    ('', 'All'),
    ('quote', 'Quote'),
    ('media', 'Image / video'),
  ];
  late final Paged<Map<String, dynamic>> _paged;
  String _kind = '';
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(testimonialsRepoProvider).list(_kind, _search, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _box.dispose();
    super.dispose();
  }

  void _apply({String? kind, String? search}) {
    _typing?.cancel();
    setState(() {
      _kind = kind ?? _kind;
      _search = search ?? _search;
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

  TestimonialCan get _can =>
      _paged.extra['can'] as TestimonialCan? ?? const TestimonialCan();
  Map<String, dynamic> get _counts => asMap(_paged.extra['counts']);

  Future<void> _form([Map<String, dynamic>? t]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TestimonialFormScreen(testimonial: t, can: _can),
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
            title: 'Testimonials',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_counts['all']) ?? 0} in total',
            actions: [
              if (_can.add)
                IconButton(
                  tooltip: 'Add testimonial',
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
                onSubmitted: (v) => _apply(search: v.trim()),
                style: AdmText.body(),
                decoration: InputDecoration(
                  hintText: 'Search name, role or text',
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
          Align(
            alignment: Alignment.centerLeft,
            child: AdmTabs(
              tabs: [
                for (final t in _tabs)
                  (
                    t.$1,
                    t.$2,
                    asInt(_counts[t.$1.isEmpty ? 'all' : t.$1]) ?? 0,
                    AdmTone.neutral,
                  ),
              ],
              selected: _tabs.indexWhere((t) => t.$1 == _kind).clamp(0, 9),
              onPick: (i) => _apply(kind: _tabs[i].$1),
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
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No testimonials',
                      emptyBody: _search.isEmpty && _kind.isEmpty
                          ? 'Testimonials will show here.'
                          : 'No testimonial matches this.',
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
    final quote = asStr(t['kind']) == 'quote';
    final published = asBool(t['published']);
    final url = asStr(t['image_url']);
    final rating = t['rating'];
    return AdmPanel(
      children: [
        AdmRow(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: url == null
                ? const AdmIconTile(Icons.format_quote_rounded)
                : Image.network(
                    url,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const AdmIconTile(Icons.format_quote_rounded),
                  ),
          ),
          title: '${t['title']}',
          subtitle: quote ? asStr(t['role']) : null,
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(quote ? 'Quote' : 'Media', tone: AdmTone.info),
              AdmBadge(
                published ? 'Published' : 'Draft',
                tone: published ? AdmTone.ok : AdmTone.neutral,
              ),
              if (rating != null) AdmBadge('★ $rating'),
              AdmBadge('Order ${t['sort_order']}'),
            ],
          ),
          onTap: () => _form(t),
        ),
      ],
    );
  }
}
