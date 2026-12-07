import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'staff_data.dart';

/// The website's Permissions window for one staff member: switches by module,
/// each marked as coming from the role or changed for this person. Only the
/// switches the signed-in person may hand on are shown.
class StaffPermissionsScreen extends ConsumerWidget {
  const StaffPermissionsScreen({super.key, required this.member});
  final StaffKey member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(staffPermissionsProvider(member));
    final d = async.value;
    if (d != null) return _Window(member: member, data: d);
    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: AsyncView<StaffPermissions>(
        value: async,
        data: (_) => const SizedBox(),
        errorText: 'Could not load the permissions.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(staffPermissionsProvider(member)),
      ),
    );
  }
}

class _Window extends ConsumerStatefulWidget {
  const _Window({required this.member, required this.data});
  final StaffKey member;
  final StaffPermissions data;

  @override
  ConsumerState<_Window> createState() => _WindowState();
}

class _WindowState extends ConsumerState<_Window> {
  late final Set<String> _on = {...widget.data.effective};
  bool _busy = false;
  String? _note;

  bool get _changed =>
      _on.length != widget.data.effective.length ||
      !_on.containsAll(widget.data.effective);

  /// Where a switch's state comes from, for the small tag under its name.
  (String, AdmTone)? _tag(String name) {
    final fromRole = widget.data.template.contains(name);
    final on = _on.contains(name);
    if (on && !fromRole) return ('Added for this person', AdmTone.info);
    if (!on && fromRole) return ('Removed for this person', AdmTone.bad);
    if (on && fromRole) return ('From the role', AdmTone.neutral);
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final msg = await ref
          .read(staffRepoProvider)
          .savePermissions(widget.member, _on.toList()..sort());
      if (!mounted) return;
      showToast(context, msg);
      ref.invalidate(staffPermissionsProvider(widget.member));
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
    final all = count == m.items.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdmPanel(
        children: [
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: PageStorageKey('perm-${m.key}'),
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
                  value: all,
                  onChanged: (v) => _setModule(m, v),
                ),
                for (final p in m.items)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(p.label, style: AdmText.body()),
                    subtitle: _tag(p.name) == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: AdmBadge(
                                _tag(p.name)!.$1,
                                tone: _tag(p.name)!.$2,
                              ),
                            ),
                          ),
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
      canPop: !_changed,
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
              subtitle: '${d.userName} · ${d.roles.join(', ')}',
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
                          'person.',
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
                            'The role gives a starting set. What you switch '
                            'here is for this person only.',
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
