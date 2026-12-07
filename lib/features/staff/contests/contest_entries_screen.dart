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
import 'contest_entry_details.dart';
import 'contests_data.dart';

enum EntriesTab { attempts, submissions, results, certificates }

/// The plain-list tabs of a contest page: Attempts (quiz), Submissions
/// (uploaded entries), Results and Certificates. Each shows what the website
/// shows to the same role.
class ContestEntriesScreen extends ConsumerStatefulWidget {
  const ContestEntriesScreen({
    super.key,
    required this.id,
    required this.name,
    required this.tab,
  });
  final int id;
  final String name;
  final EntriesTab tab;

  @override
  ConsumerState<ContestEntriesScreen> createState() => _EntriesState();
}

class _EntriesState extends ConsumerState<ContestEntriesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _status = '';
  String _search = '';
  final _field = TextEditingController();
  Timer? _typing;
  bool _busy = false;

  String get _path => widget.tab.name;

  String get _title => switch (widget.tab) {
    EntriesTab.attempts => 'Quiz attempts',
    EntriesTab.submissions => 'Submissions',
    EntriesTab.results => 'Results',
    EntriesTab.certificates => 'Certificates',
  };

  bool get _hasTabs =>
      widget.tab == EntriesTab.attempts || widget.tab == EntriesTab.submissions;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(contestsRepoProvider).entries(widget.id, _path, {
        if (_status.isNotEmpty) 'status': _status,
        if (_search.isNotEmpty) 'search': _search,
      }, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _field.dispose();
    super.dispose();
  }

  void _apply({String? status, String? search}) {
    _typing?.cancel();
    setState(() {
      _status = status ?? _status;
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

  Future<void> _push(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) unawaited(_paged.reset());
  }

  Map<String, dynamic> get _counts => asMap(_paged.extra['counts']);

  List<(String, String, int, AdmTone)> get _tabs {
    if (widget.tab == EntriesTab.attempts) {
      return [
        ('', 'All', asInt(_counts['all']) ?? 0, AdmTone.neutral),
        (
          'Submitted',
          'Submitted',
          asInt(_counts['Submitted']) ?? 0,
          AdmTone.ok,
        ),
        (
          'In progress',
          'In progress',
          asInt(_counts['In progress']) ?? 0,
          AdmTone.warn,
        ),
      ];
    }
    final names = [
      for (final s in (_paged.extra['statuses'] as List?) ?? const []) '$s',
    ];
    return [
      ('', 'All', asInt(_counts['all']) ?? 0, AdmTone.neutral),
      for (final n in names) (n, n, asInt(_counts[n]) ?? 0, AdmTone.neutral),
    ];
  }

  Future<void> _act(Future<String> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final m = await job();
      if (!mounted) return;
      showToast(context, m);
      unawaited(_paged.reset());
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _togglePublish(bool publish) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(publish ? 'Publish results?' : 'Unpublish results?'),
        content: Text(
          publish
              ? 'Students will be told and the public results board will show.'
              : 'The public results board will be hidden again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(publish ? 'Publish' : 'Unpublish'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(
      () => ref
          .read(contestsRepoProvider)
          .setResultsPublished(widget.id, publish),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) {
      final tabs = _hasTabs ? _tabs : const <(String, String, int, AdmTone)>[];
      return Scaffold(
        body: Column(
          children: [
            AdmHero(
              title: _title,
              subtitle: widget.name,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: TextField(
                  controller: _field,
                  textInputAction: TextInputAction.search,
                  onChanged: _typed,
                  onSubmitted: (v) => _apply(search: v.trim()),
                  style: AdmText.body(),
                  decoration: const InputDecoration(
                    hintText: 'Search',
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
            if (tabs.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: AdmTabs(
                  tabs: tabs,
                  selected: tabs.indexWhere((t) => t.$1 == _status).clamp(0, 9),
                  onPick: (i) => _apply(status: tabs[i].$1),
                ),
              ),
            if (widget.tab == EntriesTab.results && _paged.extra.isNotEmpty)
              _publishBar(),
            if (widget.tab == EntriesTab.certificates &&
                asBool(asMap(_paged.extra['can'])['manage']))
              _issueBar(),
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
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) => _row(_paged.items[i]),
                        ),
                      ),
                      PagedFooter(
                        paged: _paged,
                        emptyTitle: 'Nothing here yet',
                        emptyBody: 'Nothing matches this tab or search.',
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

  Future<void> _blockStaff(Map<String, dynamic> r, bool block) async {
    String? reason;
    if (block) {
      reason = await askBlockReason(context);
      if (reason == null || !mounted) return;
    }
    await _act(
      () => ref
          .read(contestsRepoProvider)
          .blockStaffCertificate(
            widget.id,
            asInt(r['user_id']) ?? 0,
            block,
            reason,
          ),
    );
  }

  Future<void> _issueStaff() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Issue campus certificates?'),
        content: const Text(
          'Certificates are made for principals, teachers, HODs and professors of the campuses in this contest.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Issue'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(
      () => ref.read(contestsRepoProvider).issueStaffCertificates(widget.id),
    );
  }

  Widget _issueBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: OutlinedButton.icon(
      onPressed: _busy ? null : _issueStaff,
      icon: const Icon(Icons.workspace_premium_rounded),
      label: const Text('Issue campus certificates'),
    ),
  );

  Widget _publishBar() {
    final published = asBool(_paged.extra['published']);
    final can = asBool(asMap(_paged.extra['can'])['publish']);
    final at = asStr(_paged.extra['published_at']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: AdmPanel(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdmBadge(
                      published ? 'Published' : 'Not published',
                      tone: published ? AdmTone.ok : AdmTone.warn,
                    ),
                    if (published && at != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(at, style: AdmText.small()),
                      ),
                  ],
                ),
              ),
              if (can)
                OutlinedButton(
                  onPressed: _busy ? null : () => _togglePublish(!published),
                  child: Text(published ? 'Unpublish' : 'Publish'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static AdmTone _statusTone(String s) => switch (s) {
    'Accepted' || 'Submitted' => AdmTone.ok,
    'Rejected' => AdmTone.bad,
    'Under review' || 'In progress' => AdmTone.warn,
    _ => AdmTone.neutral,
  };

  Widget _row(Map<String, dynamic> r) => switch (widget.tab) {
    EntriesTab.attempts => _attempt(r),
    EntriesTab.submissions => _submission(r),
    EntriesTab.results => _result(r),
    EntriesTab.certificates => _certificate(r),
  };

  String _join(List<String?> parts) =>
      parts.where((v) => (v ?? '').isNotEmpty && v != '—').join(' · ');

  Widget _attempt(Map<String, dynamic> r) {
    final percent = r['percent'];
    final status = asStr(r['status']) ?? '';
    return AdmPanel(
      children: [
        AdmRow(
          leading: AdmAvatar(asStr(r['student']) ?? '?', size: 42),
          title: asStr(r['student']) ?? '—',
          subtitle: _join([asStr(r['level']), asStr(r['category'])]),
          onTap: () => _push(
            AttemptDetailScreen(id: widget.id, attempt: asInt(r['id']) ?? 0),
          ),
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(status, tone: _statusTone(status)),
              if (status == 'Submitted')
                AdmBadge(
                  asBool(r['passed']) ? 'Passed' : 'Not passed',
                  tone: asBool(r['passed']) ? AdmTone.ok : AdmTone.neutral,
                ),
              if (percent != null)
                AdmBadge('$percent%  (${r['score']}/${r['max_score']})'),
              if ((asStr(r['time']) ?? '').isNotEmpty && r['time'] != '—')
                AdmBadge('${r['time']}'),
              if (asBool(r['has_certificate'])) const AdmBadge('Certificate'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _submission(Map<String, dynamic> r) {
    final id = asInt(r['id']) ?? 0;
    final status = asStr(r['status']) ?? '';
    final buttons = <(String, String, bool)>[
      if (asBool(r['can_accept'])) ('accept', 'Accept', false),
      if (asBool(r['can_final_accept']))
        ('final_accept', 'Final accept', false),
      if (asBool(r['can_reject'])) ('reject', 'Reject', true),
    ];
    return AdmPanel(
      children: [
        AdmRow(
          leading: AdmAvatar(asStr(r['student']) ?? '?', size: 42),
          title: asStr(r['student']) ?? '—',
          subtitle: _join([asStr(r['reference']), asStr(r['category'])]),
          onTap: () =>
              _push(SubmissionDetailScreen(id: widget.id, submission: id)),
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(status, tone: _statusTone(status)),
              if (asBool(r['winner']))
                AdmBadge(
                  r['winner_rank'] == null
                      ? 'Winner'
                      : 'Winner #${r['winner_rank']}',
                  tone: AdmTone.ok,
                ),
              if (asBool(r['exhibited'])) const AdmBadge('Exhibited'),
              if (asBool(r['auction'])) const AdmBadge('Auction'),
            ],
          ),
        ),
        if (buttons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Wrap(
              spacing: 8,
              children: [
                for (final b in buttons)
                  OutlinedButton(
                    style: b.$3
                        ? OutlinedButton.styleFrom(foregroundColor: Adm.bad)
                        : null,
                    onPressed: _busy
                        ? null
                        : () => _act(
                            () => ref
                                .read(contestsRepoProvider)
                                .submissionAction(widget.id, id, b.$1),
                          ),
                    child: Text(b.$2),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _result(Map<String, dynamic> r) {
    final upload = asBool(_paged.extra['upload']);
    return AdmPanel(
      children: [
        AdmRow(
          leading: AdmAvatar(asStr(r['student']) ?? '?', size: 42),
          title: asStr(r['student']) ?? '—',
          subtitle: _join([
            if (!upload) asStr(r['level']),
            asStr(r['category']),
          ]),
          showChevron: false,
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (upload) ...[
                AdmBadge(asStr(r['status']) ?? ''),
                if (asBool(r['winner']))
                  AdmBadge(
                    'Winner #${r['winner_rank'] ?? '—'}',
                    tone: AdmTone.ok,
                  ),
              ] else ...[
                if (r['rank'] != null)
                  AdmBadge('Rank #${r['rank']}', tone: AdmTone.ok),
                if (r['percent'] != null) AdmBadge('${r['percent']}%'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _certificate(Map<String, dynamic> r) {
    final blocked = asBool(r['blocked']);
    final staff = asBool(r['staff']);
    final canBlock = asBool(asMap(_paged.extra['can'])['manage']);
    final view = asStr(r['view_url']);
    final pdf = asStr(r['pdf_url']);
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.workspace_premium_rounded),
          title: asStr(r['name']) ?? '—',
          subtitle: _join([asStr(r['campus']), asStr(r['group'])]),
          showChevron: false,
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if ((asStr(r['type']) ?? '').isNotEmpty) AdmBadge('${r['type']}'),
              if (r['score'] != null) AdmBadge('${r['score']}%'),
              if ((asStr(r['issued_at']) ?? '').isNotEmpty)
                AdmBadge('${r['issued_at']}'),
              if (blocked) const AdmBadge('Blocked', tone: AdmTone.bad),
            ],
          ),
        ),
        if (view != null || pdf != null || (canBlock && staff))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Wrap(
              spacing: 8,
              children: [
                if (canBlock && staff)
                  OutlinedButton(
                    style: blocked
                        ? null
                        : OutlinedButton.styleFrom(foregroundColor: Adm.bad),
                    onPressed: _busy ? null : () => _blockStaff(r, !blocked),
                    child: Text(blocked ? 'Unblock' : 'Block'),
                  ),
                if (view != null)
                  OutlinedButton(
                    onPressed: () => launchUrl(
                      Uri.parse(view),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('View'),
                  ),
                if (pdf != null)
                  OutlinedButton(
                    onPressed: () => launchUrl(
                      Uri.parse(pdf),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('PDF'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
