import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../staff/staff_data.dart' show PermModule;
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'roles_data.dart';

/// The website's Permissions window for a role: one switch per permission,
/// grouped by module. Only the switches the signed-in person may hand on are
/// shown; the rest stay as they are.
class RolePermissionsScreen extends ConsumerWidget {
  const RolePermissionsScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(rolePermissionsProvider(id));
    final d = async.value;
    if (d != null) return _Window(id: id, data: d);
    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: AsyncView<RolePermissions>(
        value: async,
        data: (_) => const SizedBox(),
        errorText: 'Could not load the permissions.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(rolePermissionsProvider(id)),
      ),
    );
  }
}

class _Window extends ConsumerStatefulWidget {
  const _Window({required this.id, required this.data});
  final int id;
  final RolePermissions data;

  @override
  ConsumerState<_Window> createState() => _WindowState();
}

class _WindowState extends ConsumerState<_Window> {
  late final Set<String> _on = {...widget.data.selected};
  bool _busy = false;
  String? _note;

  /// Switches that are on but not offered to this person stay as they are, so
  /// they are not part of what is compared or sent.
  late final Set<String> _offered = {
    for (final m in widget.data.modules)
      for (final p in m.items) p.name,
  };

  Set<String> get _start => widget.data.selected.intersection(_offered);
  Set<String> get _now => _on.intersection(_offered);

  bool get _changed =>
      _now.length != _start.length || !_now.containsAll(_start);

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final msg = await ref
          .read(rolesRepoProvider)
          .savePermissions(widget.id, _now.toList()..sort());
      if (!mounted) return;
      showToast(context, msg);
      ref.invalidate(rolePermissionsProvider(widget.id));
      ref.invalidate(roleDetailProvider(widget.id));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _note = e.friendly;
      });
    }
  }

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('The switches you changed are not saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) navigator.pop();
  }

  void _setModule(PermModule m, bool on) => setState(() {
    for (final p in m.items) {
      on ? _on.add(p.name) : _on.remove(p.name);
    }
    _note = null;
  });

  Widget _module(PermModule m) {
    final count = m.items.where((p) => _on.contains(p.name)).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdmPanel(
        children: [
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: PageStorageKey('role-perm-${m.key}'),
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text(m.label, style: AdmText.strong()),
              subtitle: Text(
                '$count of ${m.items.length} on',
                style: AdmText.small(),
              ),
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: Text('All ${m.label}', style: AdmText.small()),
                  value: count == m.items.length,
                  onChanged: (v) => _setModule(m, v),
                ),
                for (final p in m.items)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(p.label, style: AdmText.body()),
                    value: _on.contains(p.name),
                    onChanged: (v) => setState(() {
                      v ? _on.add(p.name) : _on.remove(p.name);
                      _note = null;
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final groups = <String, List<PermModule>>{};
    for (final m in d.modules) {
      groups.putIfAbsent(m.group, () => []).add(m);
    }
    return PopScope(
      canPop: !_changed || _busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: 'Save permissions',
            busy: _busy,
            onPressed: _changed ? _save : null,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: 'Permissions',
              subtitle: d.name,
              leading: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              bottom: 14,
            ),
            Expanded(
              child: d.modules.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'There is nothing your role may hand on to this '
                          'role.',
                          textAlign: TextAlign.center,
                          style: AdmText.body(),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 4),
                          child: Text(
                            'Everyone with this role gets the switches that '
                            'are on.',
                            style: AdmText.small(),
                          ),
                        ),
                        for (final g in groups.entries) ...[
                          AdmHeading(g.key.isEmpty ? 'Other' : g.key),
                          for (final m in g.value) _module(m),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
