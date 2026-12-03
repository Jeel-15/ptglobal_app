import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'profile_repository.dart';

/// Searchable list bottom sheet. Loads on open; debounced search re-queries.
class PickerSheet extends StatefulWidget {
  const PickerSheet({
    super.key,
    this.allowOther = false,
    required this.title,
    required this.load,
    required this.search,
    this.selectedId,
  });
  final String title;
  final Future<List<Opt>> Function(String q) load;
  final bool search;
  final int? selectedId;

  /// Offers what was typed when it is not in the list (the website's "add
  /// manually"). Such a choice has id [otherId].
  final bool allowOther;
  static const otherId = -1;

  @override
  State<PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<PickerSheet> {
  List<Opt>? _items;
  Object? _error;
  String _q = '';
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final gen = ++_gen;
    setState(() => _error = null);
    try {
      final r = await widget.load(_q);
      if (gen == _gen && mounted) setState(() => _items = r);
    } catch (e) {
      if (gen == _gen && mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: h * .72,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Ptg.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.title,
                  style: PlainUi.of(context)
                      ? PtgText.body(18, weight: 800)
                      : PtgText.display(21, weight: 700),
                ),
              ),
            ),
            if (widget.search || widget.allowOther)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: TextField(
                  autofocus: widget.search,
                  onChanged: (v) {
                    setState(() => _q = v.trim());
                    Future<void>.delayed(const Duration(milliseconds: 350), () {
                      if (_q == v.trim() && mounted) _fetch();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Ptg.tintNavy,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            if (widget.allowOther && _q.length > 1)
              ListTile(
                leading: const Icon(Icons.add_rounded, color: Ptg.tealDark),
                title: Text(
                  'Use "$_q" (not in the list)',
                  style: PtgText.body(15, weight: 800, color: Ptg.tealDark),
                ),
                onTap: () =>
                    Navigator.pop(context, Opt(PickerSheet.otherId, _q)),
              ),
            Expanded(
              child: _error != null
                  ? Center(
                      child: TextButton(
                        onPressed: _fetch,
                        child: const Text('Could not load. Tap to retry'),
                      ),
                    )
                  : _items == null
                  ? const Center(
                      child: CircularProgressIndicator(color: Ptg.teal),
                    )
                  : _items!.isEmpty
                  ? Center(
                      child: Text(
                        'No results',
                        style: PtgText.body(15, color: Ptg.muted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _items!.length,
                      itemBuilder: (_, i) {
                        final o = _items![i];
                        final on = o.id == widget.selectedId;
                        return ListTile(
                          title: Text(
                            o.text,
                            style: PtgText.body(
                              15.5,
                              weight: on ? 850 : 700,
                              color: on ? Ptg.tealDark : Ptg.navy,
                            ),
                          ),
                          trailing: on
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Ptg.tealDark,
                                )
                              : null,
                          onTap: () => Navigator.pop(context, o),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
