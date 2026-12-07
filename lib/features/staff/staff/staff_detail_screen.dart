import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'staff_data.dart';
import 'staff_form_screen.dart';
import 'staff_permissions_screen.dart';

/// One staff member's profile, and the buttons the permissions allow.
class StaffDetailScreen extends ConsumerStatefulWidget {
  const StaffDetailScreen({super.key, required this.type, required this.id});
  final String type;
  final int id;

  @override
  ConsumerState<StaffDetailScreen> createState() => _StaffDetailState();
}

class _StaffDetailState extends ConsumerState<StaffDetailScreen> {
  bool _busy = false;
  StaffKey get _key => (type: widget.type, id: widget.id);

  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StaffFormScreen(member: _key)),
    );
    if (mounted) ref.invalidate(staffDetailProvider(_key));
  }

  Future<void> _permissions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffPermissionsScreen(member: _key),
      ),
    );
  }

  Future<void> _delete(String name) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this staff member?'),
        content: Text(
          '$name will be removed from this campus. Their login is removed '
          'too if they belong to no other campus.',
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
      final msg = await ref.read(staffRepoProvider).delete(_key);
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
    final async = ref.watch(staffDetailProvider(_key));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Staff')) : null,
      body: AsyncView<StaffDetail>(
        value: async,
        data: _body,
        errorText: 'Could not load this staff member.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(staffDetailProvider(_key)),
      ),
    );
  }

  Widget _body(StaffDetail d) => RefreshIndicator(
    edgeOffset: MediaQuery.paddingOf(context).top,
    onRefresh: () async {
      ref.invalidate(staffDetailProvider(_key));
      await ref.read(staffDetailProvider(_key).future);
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        _head(d),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              AdmReveal(child: _actions(d)),
              for (final (i, s) in d.sections.indexed) ...[
                AdmHeading(s.title),
                AdmReveal(
                  order: i + 1,
                  child: AdmPanel(
                    divided: true,
                    children: [
                      for (final r in s.rows)
                        AdmDetail(
                          icon: _rowIcon(r.$1),
                          label: r.$1,
                          value: r.$2,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  static IconData _rowIcon(String label) {
    final t = label.toLowerCase();
    const icons = [
      ('mobile', Icons.phone_rounded),
      ('email', Icons.mail_rounded),
      ('role', Icons.badge_rounded),
      ('designation', Icons.work_rounded),
      ('department', Icons.apartment_rounded),
      ('employee', Icons.pin_rounded),
      ('campus', Icons.school_rounded),
      ('type', Icons.alt_route_rounded),
      ('owner', Icons.verified_user_rounded),
      ('joined', Icons.event_rounded),
      ('status', Icons.toggle_on_rounded),
      ('board', Icons.menu_book_rounded),
      ('medium', Icons.translate_rounded),
      ('class', Icons.class_rounded),
      ('semester', Icons.calendar_month_rounded),
      ('degree', Icons.workspace_premium_rounded),
      ('major', Icons.auto_stories_rounded),
      ('name', Icons.person_rounded),
    ];
    for (final (word, icon) in icons) {
      if (t.contains(word)) return icon;
    }
    return Icons.info_rounded;
  }

  Widget _actions(StaffDetail d) {
    final phone = d.phone ?? '';
    final email = d.email ?? '';
    final actions = [
      if (phone.isNotEmpty)
        AdmAction(
          icon: Icons.call_rounded,
          label: 'Call',
          onTap: () => launchUrl(Uri(scheme: 'tel', path: phone)),
        ),
      if (email.isNotEmpty)
        AdmAction(
          icon: Icons.mail_rounded,
          label: 'Email',
          onTap: () => launchUrl(Uri(scheme: 'mailto', path: email)),
        ),
      if (d.can.assign)
        AdmAction(
          icon: Icons.admin_panel_settings_rounded,
          label: 'Permissions',
          onTap: _busy ? null : _permissions,
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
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

  Widget _head(StaffDetail d) => AdmHero(
    title: 'Staff',
    bottom: 22,
    actions: [
      if (d.can.edit)
        IconButton(
          tooltip: 'Edit staff member',
          icon: const Icon(Icons.edit_rounded),
          onPressed: _busy ? null : _edit,
        ),
      if (d.can.delete)
        PopupMenuButton<String>(
          tooltip: 'More',
          iconColor: Colors.white,
          onSelected: (_) => _delete(d.name),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'delete',
              child: Text('Delete staff member', style: AdmText.body(Adm.bad)),
            ),
          ],
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        children: [
          AdmAvatar(d.name, url: d.avatarUrl, size: 84, ring: true),
          const SizedBox(height: 10),
          Text(d.name, textAlign: TextAlign.center, style: AdmText.hero()),
          if (d.campus.isNotEmpty)
            Text(
              d.campus,
              textAlign: TextAlign.center,
              style: AdmText.small(Adm.onNavySoft),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [for (final b in d.badges) AdmBadge.of(b)],
          ),
        ],
      ),
    ),
  );
}
