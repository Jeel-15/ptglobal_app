import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/feedback.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/session/auth_models.dart';
import '../../core/ui.dart';
import '../profile/account_screen.dart';
import '../profile/contact_screen.dart';
import '../profile/help_section.dart';
import '../profile/profile_repository.dart';
import '../profile/profile_widgets.dart';
import 'edit_staff_profile_screen.dart';
import 'staff_data.dart';
import 'ui/admin_theme.dart';
import 'ui/admin_widgets.dart';

/// My Profile for school and college staff.
class StaffProfileTab extends ConsumerStatefulWidget {
  const StaffProfileTab({super.key});

  @override
  ConsumerState<StaffProfileTab> createState() => _StaffProfileState();
}

class _StaffProfileState extends ConsumerState<StaffProfileTab> {
  bool _avatarBusy = false;

  Future<void> _edit(StaffProfile p) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EditStaffProfileScreen(profile: p),
      ),
    );
    if (saved == true) ref.invalidate(staffProfileProvider);
  }

  Future<void> _pickAvatar() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (x == null) return;
    setState(() => _avatarBusy = true);
    try {
      final u = await ref.read(profileRepoProvider).uploadAvatar(x.path);
      await ref.read(sessionProvider.notifier).updateUser(u);
      ref.invalidate(staffProfileProvider);
      if (mounted) showToast(context, 'Photo updated');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.firstError('avatar') ?? e.friendly);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _avatarBusy = true);
    try {
      await ref.read(profileRepoProvider).removeAvatar();
      final u = (await ref.read(staffRepoProvider).profile()).user;
      await ref.read(sessionProvider.notifier).updateUser(u);
      ref.invalidate(staffProfileProvider);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _avatarSheet(bool hasPhoto) async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdmRow(
              icon: Icons.photo_library_outlined,
              title: 'Choose from gallery',
              onTap: () => Navigator.pop(c, 'pick'),
            ),
            if (hasPhoto)
              AdmRow(
                icon: Icons.delete_outline_rounded,
                title: 'Remove photo',
                danger: true,
                onTap: () => Navigator.pop(c, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (pick == 'pick') await _pickAvatar();
    if (pick == 'remove') await _removeAvatar();
  }

  void _push(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider.select((s) => s.user));
    final async = ref.watch(staffProfileProvider);
    final p = async.value;
    final user = p?.user ?? session;
    return Scaffold(
      body: RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top,
        onRefresh: () async {
          ref.invalidate(staffProfileProvider);
          await ref
              .read(staffProfileProvider.future)
              .then((_) => null)
              .catchError((_) => null);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _hero(user, p, session?.role),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AdmHeading('My details'),
                  if (p == null && async.isLoading)
                    const AdmLoading(rows: 3)
                  else if (p == null)
                    StateMessage.error(
                      asApiError(async.error, 'Could not load your profile.'),
                      onRetry: () => ref.invalidate(staffProfileProvider),
                      compact: true,
                    )
                  else
                    AdmPanel(divided: true, children: _details(p)),
                  if (p != null && p.scopeLabels.isNotEmpty) ...[
                    const AdmHeading('I teach'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final l in p.scopeLabels) AdmBadge(l)],
                    ),
                  ],
                  const AdmHeading('Settings'),
                  AdmPanel(
                    divided: true,
                    children: [
                      AdmRow(
                        icon: Icons.lock_rounded,
                        title: 'Account & security',
                        subtitle: 'Password, delete account',
                        onTap: () => _push(const AccountScreen()),
                      ),
                      AdmRow(
                        icon: Icons.support_agent_rounded,
                        title: 'Contact support',
                        subtitle: 'Send us a message',
                        onTap: () => _push(const ContactScreen()),
                      ),
                    ],
                  ),
                  const AdmHeading('About'),
                  AdmPanel(
                    divided: true,
                    children: [
                      for (final (icon, label, path) in HelpSection.staffLinks)
                        AdmRow(
                          icon: icon,
                          title: label,
                          chevron: Icons.open_in_new_rounded,
                          onTap: () => HelpSection.open(path),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  OutlinedButton.icon(
                    onPressed: () => confirmSignOut(context, ref),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Adm.bad,
                      side: const BorderSide(color: Adm.lineStrong),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Sign out'),
                  ),
                  const VersionLine(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Photo, name and role on the navy band.
  Widget _hero(AuthUser? user, StaffProfile? p, String? role) => AdmHero(
    leading: const SizedBox(width: 14),
    title: 'Profile',
    bottom: 22,
    child: Column(
      children: [
        const SizedBox(height: 6),
        Semantics(
          button: true,
          label: 'Change photo',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _avatarBusy
                ? null
                : () => _avatarSheet(user?.avatarUrl != null),
            child: Stack(
              children: [
                AdmAvatar(
                  user?.name ?? '',
                  url: user?.avatarUrl,
                  size: 88,
                  ring: true,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 15,
                    backgroundColor: Colors.white,
                    child: _avatarBusy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Adm.navy,
                            ),
                          )
                        : const Icon(
                            Icons.photo_camera_rounded,
                            size: 16,
                            color: Adm.navy,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            user?.name ?? '',
            textAlign: TextAlign.center,
            style: AdmText.hero(),
          ),
        ),
        Text(
          p?.roleLabel ?? role ?? 'Staff',
          style: AdmText.strong(Adm.onNavySoft),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: p == null ? null : () => _edit(p),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Adm.ink,
            disabledBackgroundColor: const Color(0x40FFFFFF),
            minimumSize: const Size(160, 44),
          ),
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Edit profile'),
        ),
      ],
    ),
  );

  List<Widget> _details(StaffProfile p) {
    Widget row(IconData icon, String label, String? value) =>
        AdmDetail(icon: icon, label: label, value: value ?? '');
    return [
      row(Icons.mail_rounded, 'Email', p.user.email),
      row(Icons.phone_rounded, 'Phone', p.user.phone),
      for (final c in p.campuses)
        row(
          c.isCollege ? Icons.account_balance_rounded : Icons.school_rounded,
          c.isCollege ? 'College' : 'School',
          [c.name, c.line].where((v) => v.isNotEmpty).join('\n'),
        ),
      row(Icons.badge_rounded, 'Role', p.roleLabel),
      row(Icons.event_available_rounded, 'Member since', p.memberSince),
      if (p.lastLogin != null)
        row(Icons.login_rounded, 'Last sign-in', p.lastLogin),
    ];
  }
}
