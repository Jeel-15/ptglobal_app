import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'page_hero_form_screen.dart';
import 'page_heroes_data.dart';

/// The website's Page heroes page: the banner and heading at the top of each
/// public page. A page that has no hero yet uses the website's default text.
class PageHeroesScreen extends ConsumerStatefulWidget {
  const PageHeroesScreen({super.key});

  @override
  ConsumerState<PageHeroesScreen> createState() => _PageHeroesState();
}

class _PageHeroesState extends ConsumerState<PageHeroesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(pageHeroesRepoProvider).list(_search, page),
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

  PageHeroCan get _can =>
      _paged.extra['can'] as PageHeroCan? ?? const PageHeroCan();

  Future<void> _form([Map<String, dynamic>? hero]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PageHeroFormScreen(hero: hero, can: _can),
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
            title: 'Page heroes',
            subtitle: _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} in total',
            actions: [
              // The website lists only the pages with no hero in its add form.
              if (_can.add && (asInt(_paged.extra['free_pages']) ?? 0) > 0)
                IconButton(
                  tooltip: 'Add page hero',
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
                  hintText: 'Search page or title',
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
                      emptyTitle: 'No page heroes',
                      emptyBody: _search.isEmpty
                          ? 'Pages use the website\'s default heading until a hero is added.'
                          : 'No page hero matches this search.',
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

  Widget _row(Map<String, dynamic> h) {
    final published = asBool(h['published']);
    final url = asStr(h['image_url']);
    return AdmPanel(
      children: [
        AdmRow(
          leading: url == null
              ? const AdmIconTile(Icons.view_carousel_rounded)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    url,
                    width: 64,
                    height: 32,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const AdmIconTile(Icons.view_carousel_rounded),
                  ),
                ),
          title: '${h['label']}',
          subtitle: '${h['title']}',
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                published ? 'Published' : 'Draft',
                tone: published ? AdmTone.ok : AdmTone.neutral,
              ),
              AdmBadge('${h['page_key']}'),
            ],
          ),
          onTap: () => _form(h),
        ),
      ],
    );
  }
}
