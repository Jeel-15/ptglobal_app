import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';

/// The Registrations tab of a contest: who registered, their status and
/// payment. A role with the payment permission can mark students paid from
/// the school deposit, as on the website.
class RegistrationsScreen extends ConsumerStatefulWidget {
  const RegistrationsScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  ConsumerState<RegistrationsScreen> createState() => _RegState();
}

class _RegState extends ConsumerState<RegistrationsScreen> {
  late final Paged<RegistrationRow> _paged;
  RegistrationFilters _f = const RegistrationFilters();
  final _search = TextEditingController();
  final _picked = <int>{};
  Timer? _typing;
  bool _busy = false;

  static const _tabs = [
    ('', 'All', 'all'),
    ('Confirmed', 'Confirmed', 'Confirmed'),
    ('Pending', 'Pending', 'Pending'),
    ('Cancelled', 'Cancelled', 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();
    _paged = Paged<RegistrationRow>(
      (page) =>
          ref.read(contestsRepoProvider).registrations(widget.id, _f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(RegistrationFilters f) {
    _typing?.cancel();
    setState(() {
      _f = f;
      _picked.clear();
    });
    _paged.reset();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _f.search) _apply(_f.copy(search: v.trim()));
    });
  }

  ContestCounts get _counts =>
      _paged.extra['counts'] as ContestCounts? ?? const ContestCounts();
  bool get _canApprove => _paged.extra['approve'] == true;

  Future<void> _markPaid() async {
    if (_busy || _picked.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Mark ${_picked.length} paid?'),
        content: const Text(
          'They will be marked paid from the school deposit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Mark paid'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final m = await ref
          .read(contestsRepoProvider)
          .approvePaid(widget.id, _picked.toList());
      if (!mounted) return;
      showToast(context, m);
      _picked.clear();
      unawaited(_paged.reset());
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      bottomNavigationBar: _picked.isEmpty
          ? null
          : AdmBottomBar(
              child: AdmButton(
                label: 'Mark ${_picked.length} paid',
                busy: _busy,
                onPressed: _markPaid,
              ),
            ),
      body: Column(
        children: [
          AdmHero(
            title: 'Registrations',
            subtitle: widget.name,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                onSubmitted: (v) => _apply(_f.copy(search: v.trim())),
                style: AdmText.body(),
                decoration: const InputDecoration(
                  hintText: 'Search student, school or code',
                  fillColor: Colors.white,
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 21,
                    color: Adm.muted,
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
                  (t.$1, t.$2, _counts.of(t.$3), AdmTone.neutral),
              ],
              selected: _tabs.indexWhere((t) => t.$1 == _f.status).clamp(0, 9),
              onPick: (i) => _apply(_f.copy(status: _tabs[i].$1)),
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
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No registrations',
                      emptyBody: 'Nobody matches this tab or search.',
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

  static AdmTone _regTone(String s) => switch (s) {
    'Confirmed' => AdmTone.ok,
    'Cancelled' => AdmTone.neutral,
    _ => AdmTone.warn,
  };

  static AdmTone _payTone(String k) => switch (k) {
    'paid' => AdmTone.ok,
    'failed' => AdmTone.bad,
    'pending' => AdmTone.warn,
    _ => AdmTone.neutral,
  };

  Widget _row(RegistrationRow r) {
    final paid = _paged.extra['paid'] == true;
    final pickable = _canApprove && paid && r.unpaid;
    final on = _picked.contains(r.id);
    return AdmPanel(
      children: [
        AdmRow(
          leading: pickable
              ? Checkbox(
                  value: on,
                  onChanged: (_) => setState(
                    () => on ? _picked.remove(r.id) : _picked.add(r.id),
                  ),
                )
              : AdmAvatar(r.student, size: 42),
          title: r.student,
          subtitle: [
            r.campus,
            r.category,
          ].where((v) => v.isNotEmpty && v != '—').join(' · '),
          showChevron: false,
          onTap: pickable
              ? () => setState(
                  () => on ? _picked.remove(r.id) : _picked.add(r.id),
                )
              : null,
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(r.regStatus, tone: _regTone(r.regStatus)),
              if (paid) AdmBadge(r.payStatus, tone: _payTone(r.payKey)),
              if (paid && r.amount.isNotEmpty) AdmBadge(r.amount),
              if ((r.srn ?? '').isNotEmpty) AdmBadge(r.srn!),
            ],
          ),
        ),
      ],
    );
  }
}
