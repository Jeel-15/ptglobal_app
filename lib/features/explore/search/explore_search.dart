import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../poster.dart';

/// One thing that can be found from Explore search.
class SearchEntry {
  const SearchEntry({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.image,
  });
  final String kind;
  final String title;
  final String subtitle;
  final String? image;
  final VoidCallback onTap;

  bool matches(String q) =>
      title.toLowerCase().contains(q) || subtitle.toLowerCase().contains(q);
}

/// Searches everything Explore already shows, in one place: contests, events,
/// art, books and articles. The filter chips narrow it by kind.
class ExploreSearchScreen extends StatefulWidget {
  const ExploreSearchScreen({super.key, required this.entries});
  final List<SearchEntry> entries;

  @override
  State<ExploreSearchScreen> createState() => _ExploreSearchScreenState();
}

class _ExploreSearchScreenState extends State<ExploreSearchScreen> {
  final _text = TextEditingController();
  String _q = '';
  String? _kind;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kinds = {for (final e in widget.entries) e.kind}.toList();
    final q = _q.trim().toLowerCase();
    final shown = [
      for (final e in widget.entries)
        if ((_kind == null || e.kind == _kind) && (q.isEmpty || e.matches(q)))
          e,
    ];
    return Scaffold(
      backgroundColor: Ptg.room,
      appBar: AppBar(
        backgroundColor: Ptg.room,
        foregroundColor: Colors.white,
        title: TextField(
          controller: _text,
          autofocus: true,
          onChanged: (v) => setState(() => _q = v),
          style: PtgText.body(16, color: Colors.white),
          cursorColor: Ptg.orange,
          decoration: InputDecoration(
            hintText: 'Search contests, events, art, books…',
            hintStyle: PtgText.body(16, color: Colors.white54),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: _q.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () {
                      _text.clear();
                      setState(() => _q = '');
                    },
                  ),
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              children: [
                for (final k in [null, ...kinds])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        k ?? 'All',
                        style: PtgText.body(
                          13.5,
                          weight: 800,
                          color: _kind == k ? Ptg.navy : Colors.white,
                        ),
                      ),
                      selected: _kind == k,
                      selectedColor: Ptg.orange,
                      backgroundColor: Ptg.navy,
                      side: const BorderSide(color: Colors.white24),
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _kind = k),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Text(
                      q.isEmpty
                          ? 'Nothing to show yet.'
                          : 'No match for “$_q”.',
                      style: PtgText.body(15, color: Colors.white70),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final e = shown[i];
                      return Pressable(
                        onTap: e.onTap,
                        scale: .98,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Ptg.navy,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Row(
                            children: [
                              Poster(
                                title: e.title,
                                url: e.image,
                                width: 56,
                                height: 56,
                                radius: 12,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: PtgText.body(
                                        15,
                                        weight: 900,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      [
                                        e.kind,
                                        e.subtitle,
                                      ].where((s) => s.isNotEmpty).join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: PtgText.body(
                                        12.5,
                                        weight: 700,
                                        color: Colors.white60,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
