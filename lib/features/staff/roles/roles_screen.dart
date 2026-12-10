import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../staff/staff_data.dart' show ConsoleCampus;
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'role_detail_screen.dart';
import 'role_form_screen.dart';
import 'roles_data.dart';

/// The website's Campus roles page: choose a school or college, then see the
/// roles it can give to its staff.
class RolesScreen extends ConsumerStatefulWidget {
  const RolesScreen({super.key});

  @override
  ConsumerState<RolesScreen> createState() => _RolesState();
}

class _RolesState extends ConsumerState<RolesScreen> {
  late final Paged<CampusRole> _paged;
  final _search = TextEditingController();
  Timer? _typing;
  ConsoleCampus? _campus;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _paged = Paged<CampusRole>(
      (page) => ref.read(rolesRepoProvider).list(_campus, _q, page),
    );
    _load();
  }

  /// The first call has no campus: it brings the campuses. With only one,
  /// that one is chosen for the person.
  Future<void> _load() async {
    await _paged.reset();
    if (!mounted || _campus != null) return;
    if (_campuses.length == 1) {
      _campus = _campuses.first;
      await _paged.reset();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  List<ConsoleCampus> get _campuses =>
      (_paged.extra['campuses'] as List?)?.cast<ConsoleCampus>() ?? const [];
  bool get _canAdd => _paged.extra['canAdd'] as bool? ?? false;
  int get _total => _paged.extra['total'] as int? ?? 0;

  void _pick(ConsoleCampus? c) {
    setState(() => _campus = c);
    _paged.reset();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || v.trim() == _q) return;
      _q = v.trim();
      _paged.reset();
    });
  }

  Future<void> _chooseCampus() async {
    final c = await showModalBottomSheet<ConsoleCampus>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          children: [
            Text('Choose a campus', style: AdmText.title()),
            const SizedBox(height: 8),
            for (final c in _campuses)
              ListTile(
                leading: Icon(
                  c.type == 'college'
                      ? Icons.account_balance_rounded
                      : Icons.school_rounded,
                  color: Adm.navy,
                ),
                title: Text(c.name),
                subtitle: Text(c.type == 'college' ? 'College' : 'School'),
                selected: c == _campus,
                onTap: () => Navigator.pop(context, c),
              ),
          ],
        ),
      ),
    );
    if (c != null && c != _campus) _pick(c);
  }

  Future<void> _open(int id) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => RoleDetailScreen(id: id)));
    if (mounted) unawaited(_paged.reset());
  }

  Future<void> _add() async {
    final id = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(builder: (_) => RoleFormScreen(campus: _campus)),
    );
    if (!mounted) return;
    await _paged.reset();
    // A new role starts with no switches: go straight to its page.
    if (id != null && mounted) await _open(id);
  }

  /// The server refused the list: the role lost access, so no old buttons.
  bool get _refused => _paged.error?.kind == ApiErrorKind.forbidden;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      floatingActionButton: _canAdd && _campus != null && !_refused
          ? FloatingActionButton.extended(
              backgroundColor: Adm.navy,
              foregroundColor: Colors.white,
              onPressed: _add,
              icon: const Icon(Icons.add_moderator_rounded),
              label: const Text('Add role'),
            )
          : null,
      body: _body(),
    ),
  );

  Widget _body() {
    final campus = _campus;
    return Column(
      children: [
        AdmHero(
          title: 'Campus roles',
          subtitle: campus == null
              ? (_paged.loading ? 'Loading…' : 'Choose a school or college')
              : '${campus.name} · $_total',
          actions: [
            if (_campuses.length > 1)
              IconButton(
                tooltip: 'Change campus',
                icon: const Icon(Icons.swap_horiz_rounded),
                onPressed: _chooseCampus,
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: TextField(
              controller: _search,
              enabled: campus != null,
              textInputAction: TextInputAction.search,
              onChanged: _typed,
              style: AdmText.body(),
              decoration: InputDecoration(
                hintText: 'Search role name or note',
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
                          _typed('');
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
                  if (campus == null && !_paged.loading && _paged.error == null)
                    _campusList()
                  else ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No roles here',
                      emptyBody: _q.isEmpty
                          ? 'Roles of this campus will show here.'
                          : 'No role matches this search.',
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 90)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _campusList() {
    if (_campuses.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: Text('No school or college is linked to you.')),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      sliver: SliverToBoxAdapter(
        child: AdmPanel(
          divided: true,
          children: [
            for (final c in _campuses)
              AdmRow(
                icon: c.type == 'college'
                    ? Icons.account_balance_rounded
                    : Icons.school_rounded,
                title: c.name,
                subtitle: c.type == 'college' ? 'College' : 'School',
                onTap: () => _pick(c),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(CampusRole r) => AdmPanel(
    children: [
      AdmRow(
        icon: r.isSystem
            ? Icons.lock_rounded
            : Icons.admin_panel_settings_rounded,
        title: r.name,
        subtitle: [
          if ((r.parent ?? '').isNotEmpty) 'Under ${r.parent}',
          '${r.permissionsCount} permission${r.permissionsCount == 1 ? '' : 's'}',
        ].join('\n'),
        footer: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            AdmBadge(r.isSystem ? 'System' : 'Custom'),
            if (!r.active) const AdmBadge('Inactive', tone: AdmTone.warn),
          ],
        ),
        onTap: () => _open(r.id),
      ),
    ],
  );
}
