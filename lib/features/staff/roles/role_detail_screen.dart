import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'role_fields_screen.dart';
import 'role_form_screen.dart';
import 'role_permissions_screen.dart';
import 'roles_data.dart';

/// One campus role: what it is, and the buttons the permissions allow.
class RoleDetailScreen extends ConsumerStatefulWidget {
  const RoleDetailScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<RoleDetailScreen> createState() => _RoleDetailState();
}

class _RoleDetailState extends ConsumerState<RoleDetailScreen> {
  bool _busy = false;

  Future<void> _go(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) ref.invalidate(roleDetailProvider(widget.id));
  }

  Future<void> _delete(String name) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this role?'),
        content: Text(
          '$name will be removed. A role that still has people cannot be '
          'deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final msg = await ref.read(rolesRepoProvider).delete(widget.id);
      if (!mounted) return;
      showToast(context, msg);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, e.friendly, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(roleDetailProvider(widget.id));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Role')) : null,
      body: AsyncView<CampusRole>(
        value: async,
        data: _body,
        errorText: 'Could not load this role.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(roleDetailProvider(widget.id)),
      ),
    );
  }

  Widget _body(CampusRole r) => RefreshIndicator(
    edgeOffset: MediaQuery.paddingOf(context).top,
    onRefresh: () async {
      ref.invalidate(roleDetailProvider(widget.id));
      await ref.read(roleDetailProvider(widget.id).future);
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        _head(r),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              AdmReveal(child: _actions(r)),
              const AdmHeading('About this role'),
              AdmReveal(
                order: 1,
                child: AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.school_rounded,
                      label: 'Campus',
                      value: r.campus,
                    ),
                    AdmDetail(
                      icon: Icons.alt_route_rounded,
                      label: 'Type',
                      value: r.scope == 'college' ? 'College' : 'School',
                    ),
                    if ((r.parent ?? '').isNotEmpty)
                      AdmDetail(
                        icon: Icons.account_tree_rounded,
                        label: 'Under',
                        value: r.parent!,
                      ),
                    AdmDetail(
                      icon: Icons.toggle_on_rounded,
                      label: 'Status',
                      value: r.active ? 'Active' : 'Inactive',
                    ),
                    AdmDetail(
                      icon: Icons.shield_rounded,
                      label: 'Permissions',
                      value: '${r.permissionsCount}',
                    ),
                    AdmDetail(
                      icon: Icons.list_alt_rounded,
                      label: 'Extra form fields',
                      value: '${r.fieldsCount}',
                    ),
                    if (r.description.isNotEmpty)
                      AdmDetail(
                        icon: Icons.notes_rounded,
                        label: 'Description',
                        value: r.description,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _actions(CampusRole r) {
    final actions = [
      if (r.can.assign)
        AdmAction(
          icon: Icons.admin_panel_settings_rounded,
          label: 'Permissions',
          onTap: _busy ? null : () => _go(RolePermissionsScreen(id: r.id)),
        ),
      // Anyone who can open the role can read its form fields; the screen
      // itself shows them without Save when the role may not edit.
      AdmAction(
        icon: Icons.list_alt_rounded,
        label: 'Form fields',
        onTap: _busy ? null : () => _go(RoleFieldsScreen(id: r.id)),
      ),
    ];
    return AdmPanel(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final a in actions) Expanded(child: a)],
        ),
      ],
    );
  }

  Widget _head(CampusRole r) => AdmHero(
    title: 'Campus role',
    bottom: 22,
    actions: [
      if (r.can.edit)
        IconButton(
          tooltip: 'Edit role',
          icon: const Icon(Icons.edit_rounded),
          onPressed: _busy ? null : () => _go(RoleFormScreen(role: r)),
        ),
      if (r.can.delete)
        PopupMenuButton<String>(
          tooltip: 'More',
          iconColor: Colors.white,
          onSelected: (_) => _delete(r.name),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'delete',
              child: Text('Delete role', style: AdmText.body(Adm.bad)),
            ),
          ],
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        children: [
          Text(r.name, textAlign: TextAlign.center, style: AdmText.hero()),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              AdmBadge(r.isSystem ? 'System' : 'Custom'),
              AdmBadge(
                r.active ? 'Active' : 'Inactive',
                tone: r.active ? AdmTone.ok : AdmTone.warn,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
