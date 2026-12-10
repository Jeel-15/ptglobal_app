import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/providers.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'student_detail_screen.dart';
import 'student_form_screen.dart';
import 'student_import_screen.dart';
import 'students_data.dart';

/// The website's Students page: tabs with counts, filters, search, and the
/// students of your own school or college.
class StudentsScreen extends ConsumerStatefulWidget {
  const StudentsScreen({super.key, this.initialTab = 'all'});
  final String initialTab;

  @override
  ConsumerState<StudentsScreen> createState() => _StudentsState();
}

class _StudentsState extends ConsumerState<StudentsScreen> {
  static const _tabs = ['all', 'pending', 'approved', 'rejected'];
  static const _tabLabels = ['All', 'Pending', 'Approved', 'Rejected'];

  late final Paged<StudentRow> _paged;
  late StudentFilters _f = StudentFilters(tab: widget.initialTab);
  final _search = TextEditingController();
  Timer? _typing;

  /// Selection mode (only for a person who may verify OTP).
  bool _selecting = false;
  final _picked = <int>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _paged = Paged<StudentRow>(
      (page) => ref.read(studentsRepoProvider).list(_f, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _apply(StudentFilters f) {
    _typing?.cancel();
    setState(() {
      _f = f;
      _picked.clear();
    });
    _paged.reset();
  }

  /// Search as the person types, once they pause.
  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _f.search) _apply(_f.copy(search: v.trim()));
    });
  }

  StudentCounts get _counts =>
      _paged.extra['counts'] as StudentCounts? ?? const StudentCounts();
  StudentListCan get _can =>
      _paged.extra['can'] as StudentListCan? ?? const StudentListCan();

  Future<void> _push(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    // It may have been added, changed or approved there.
    if (mounted) unawaited(_paged.reset());
  }

  void _stopSelecting() => setState(() {
    _selecting = false;
    _picked.clear();
  });

  void _toggle(int id) => setState(() {
    if (!_picked.add(id)) _picked.remove(id);
  });

  Future<void> _verify() async {
    if (_busy || _picked.isEmpty) return;
    final n = _picked.length;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Verify OTP for $n ${n == 1 ? 'student' : 'students'}?'),
        content: const Text(
          'Their mobile is marked verified and a pending account is approved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final msg = await ref
          .read(studentsRepoProvider)
          .verifyOtp(_picked.toList());
      if (!mounted) return;
      showToast(context, msg);
      _stopSelecting();
      await _paged.reset();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _filters() async {
    final next = await showModalBottomSheet<StudentFilters>(
      context: context,
      isScrollControlled: true,
      builder: (c) {
        // A school-only (or college-only) person has one track: nothing to choose.
        final u = ref.read(sessionProvider).user;
        final one =
            (u?.schoolIds.isNotEmpty ?? false) !=
            (u?.collegeIds.isNotEmpty ?? false);
        return _FilterSheet(initial: _f, showTrack: !one);
      },
    );
    if (next != null) _apply(next);
  }

  /// The navy band: title and tools, or the selection while selecting.
  Widget _header() {
    final filtered = _f.track != null || _f.otp != null;
    final total = _counts.all;
    return AdmHero(
      title: _selecting ? '${_picked.length} selected' : 'Students',
      subtitle: _selecting
          ? 'Tick the ones to verify'
          : _paged.extra.isEmpty
          ? (_paged.error != null ? 'Could not load' : 'Loading…')
          : '$total in your campus',
      leading: _selecting
          ? IconButton(
              tooltip: 'Stop selecting',
              icon: const Icon(Icons.close_rounded),
              onPressed: _stopSelecting,
            )
          : null,
      actions: _selecting
          ? [
              TextButton(
                onPressed: () => setState(
                  () => _picked.addAll([
                    for (final s in _paged.items)
                      if (!s.otpVerified) s.id,
                  ]),
                ),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Select all'),
              ),
            ]
          : [
              if (_can.verifyOtp)
                IconButton(
                  tooltip: 'Select students',
                  icon: const Icon(Icons.checklist_rounded),
                  onPressed: () => setState(() => _selecting = true),
                ),
              if (_can.import)
                IconButton(
                  tooltip: 'Import CSV',
                  icon: const Icon(Icons.upload_file_rounded),
                  onPressed: () => _push(const StudentImportScreen()),
                ),
              IconButton(
                tooltip: 'Filters',
                icon: Badge(
                  isLabelVisible: filtered,
                  smallSize: 9,
                  backgroundColor: Colors.white,
                  child: const Icon(Icons.tune_rounded),
                ),
                onPressed: _filters,
              ),
            ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onChanged: _typed,
          onSubmitted: (v) => _apply(_f.copy(search: v.trim())),
          style: AdmText.body(),
          decoration: InputDecoration(
            hintText: 'Search name, email, phone or campus',
            fillColor: Colors.white,
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 21,
              color: Adm.muted,
            ),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Adm.muted,
                    ),
                    onPressed: () {
                      _search.clear();
                      _apply(_f.copy(search: ''));
                    },
                  ),
          ),
        ),
      ),
    );
  }

  /// The person works for a single school or college.
  bool get _oneCampus {
    final u = ref.read(sessionProvider).user;
    return u != null && u.schoolIds.length + u.collegeIds.length == 1;
  }

  /// The server refused the list: the role lost access, so no old buttons.
  bool get _refused => _paged.error?.kind == ApiErrorKind.forbidden;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => PopScope(
      // Back leaves selection first, then the page.
      canPop: !_selecting,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _stopSelecting();
      },
      child: Scaffold(
        floatingActionButton: _can.create && !_selecting && !_refused
            ? FloatingActionButton.extended(
                backgroundColor: Adm.navy,
                foregroundColor: Colors.white,
                onPressed: () => _push(const StudentFormScreen()),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add student'),
              )
            : null,
        bottomNavigationBar: _selecting
            ? AdmBottomBar(
                child: AdmButton(
                  label: 'Verify OTP (${_picked.length})',
                  icon: Icons.verified_rounded,
                  busy: _busy,
                  onPressed: _picked.isEmpty ? null : _verify,
                ),
              )
            : null,
        body: _body(),
      ),
    ),
  );

  Widget _body() {
    final items = _paged.items;
    final counts = _counts;
    const tones = [AdmTone.neutral, AdmTone.warn, AdmTone.ok, AdmTone.bad];
    return Column(
      children: [
        // Search and tabs stay put while the list scrolls.
        _header(),
        Align(
          alignment: Alignment.centerLeft,
          child: AdmTabs(
            tabs: [
              for (var i = 0; i < _tabs.length; i++)
                (
                  _tabs[i],
                  _tabLabels[i],
                  _paged.extra.isEmpty ? -1 : counts.of(_tabs[i]),
                  tones[i],
                ),
            ],
            selected: _tabs.indexOf(_f.tab),
            onPick: (i) => _apply(_f.copy(tab: _tabs[i])),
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
                  if (_f.track != null || _f.otp != null)
                    SliverToBoxAdapter(child: _applied()),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => _row(items[i]),
                    ),
                  ),
                  PagedFooter(
                    paged: _paged,
                    emptyTitle: 'No students here',
                    emptyBody: _f.search.isEmpty && _f.tab == 'all'
                        ? 'Students of your campus will show here.'
                        : 'No student matches this tab, filter or search.',
                  ),
                  // Room so the "Add student" button never hides a row.
                  const SliverToBoxAdapter(child: SizedBox(height: 90)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The filters in force, each removable with one tap.
  Widget _applied() {
    Widget chip(String text, StudentFilters without) => InputChip(
      label: Text(text),
      backgroundColor: Adm.tile,
      side: BorderSide.none,
      deleteIcon: const Icon(Icons.close_rounded, size: 16),
      deleteButtonTooltipMessage: 'Remove filter',
      onDeleted: () => _apply(without),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Wrap(
        spacing: 8,
        children: [
          if (_f.track != null)
            chip(
              _f.track == 'school' ? 'School' : 'College',
              _f.copy(track: null),
            ),
          if (_f.otp != null)
            chip(
              _f.otp == 'verified' ? 'OTP verified' : 'OTP not verified',
              _f.copy(otp: null),
            ),
        ],
      ),
    );
  }

  Widget _row(StudentRow s) {
    final pickable = !s.otpVerified;
    final picked = _picked.contains(s.id);
    final tone = switch (s.approval) {
      'approved' => AdmTone.ok,
      'rejected' => AdmTone.bad,
      _ => AdmTone.warn,
    };
    final row = AdmPanel(
      children: [
        Ink(
          color: picked ? Adm.tile : Colors.transparent,
          child: AdmRow(
            leading: _selecting
                ? SizedBox(
                    width: 44,
                    height: 44,
                    child: Checkbox(
                      value: picked,
                      onChanged: pickable ? (_) => _toggle(s.id) : null,
                    ),
                  )
                : AdmAvatar(s.name),
            title: s.name,
            subtitle: [
              if ((s.email ?? '').isNotEmpty) s.email!,
              [
                s.trackLabel,
                // One campus: every row would say the same name.
                if (!_oneCampus) s.campus,
                s.source,
              ].where((v) => v.isNotEmpty).join(' · '),
            ].join('\n'),
            footer: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                AdmBadge(s.approvalLabel, tone: tone),
                if (!s.active) const AdmBadge('Inactive'),
                if (!s.otpVerified) const AdmBadge('OTP pending'),
              ],
            ),
            showChevron: !_selecting,
            onTap: _selecting
                ? (pickable ? () => _toggle(s.id) : null)
                : () => _push(StudentDetailScreen(id: s.id)),
            onLongPress: !_selecting && _can.verifyOtp && pickable
                ? () => setState(() {
                    _selecting = true;
                    _picked.add(s.id);
                  })
                : null,
          ),
        ),
      ],
    );
    // In selection mode, the ones with nothing to verify step back.
    return _selecting && !pickable ? Opacity(opacity: .5, child: row) : row;
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, this.showTrack = true});
  final StudentFilters initial;
  final bool showTrack;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _track = widget.initial.track;
  late String? _otp = widget.initial.otp;

  Widget _group(
    String title,
    List<(String?, String)> options,
    String? value,
    ValueChanged<String?> pick,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(title, style: AdmText.label()),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(o.$2),
              selected: value == o.$1,
              onSelected: (_) => pick(o.$1),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Filters', style: AdmText.title()),
          if (widget.showTrack)
            _group(
              'Track',
              const [
                (null, 'Any'),
                ('school', 'School'),
                ('college', 'College'),
              ],
              _track,
              (v) => setState(() => _track = v),
            ),
          _group(
            'OTP',
            const [
              (null, 'Any'),
              ('verified', 'Verified'),
              ('not_verified', 'Not verified'),
            ],
            _otp,
            (v) => setState(() => _otp = v),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(widget.initial.copy(track: null, otp: null)),
                  child: const Text('Reset'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(widget.initial.copy(track: _track, otp: _otp)),
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
