import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/pip_refresh.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../../core/session/auth_models.dart';
import '../home/data/dashboard.dart';
import 'account_screen.dart';
import 'contact_screen.dart';
import 'edit_profile_screen.dart';
import 'help_section.dart';
import 'profile_repository.dart';
import 'passport_screen.dart';
import 'profile_widgets.dart';

/// Profile: who you are, what is left to fill, your details (open on tap),
/// settings, legal links, and sign out kept apart at the bottom.
class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key, this.onOpenMine, this.onOpenCertificates});

  /// Shortcuts behind the numbers in the header.
  final VoidCallback? onOpenMine;
  final VoidCallback? onOpenCertificates;

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  bool _avatarBusy = false;

  void _toast(String m) => showToast(context, m);

  Future<void> _afterChange() async {
    ref.invalidate(profileProvider);
    unawaited(ref.read(dashboardProvider.notifier).refresh());
  }

  Future<void> _edit(ProfileData d) async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(FadeUpRoute(builder: (_) => EditProfileScreen(data: d)));
    if (saved == true) await _afterChange();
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
      await _afterChange();
      _toast('Photo updated');
    } on ApiException catch (e) {
      _toast(e.firstError('avatar') ?? e.friendly);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _avatarBusy = true);
    try {
      await ref.read(profileRepoProvider).removeAvatar();
      final u = (await ref.read(profileRepoProvider).get()).user;
      await ref.read(sessionProvider.notifier).updateUser(u);
      await _afterChange();
    } on ApiException catch (e) {
      _toast(e.friendly);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _avatarSheet(bool hasPhoto) async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: Ptg.teal),
              title: Text(
                'Choose from gallery',
                style: PtgText.body(16, weight: 800),
              ),
              onTap: () => Navigator.pop(c, 'pick'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Ptg.danger,
                ),
                title: Text(
                  'Remove photo',
                  style: PtgText.body(16, weight: 800),
                ),
                onTap: () => Navigator.pop(c, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (pick == 'pick') await _pickAvatar();
    if (pick == 'remove') await _removeAvatar();
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Sign out?', style: PtgText.display(22)),
        content: Text(
          'You can sign back in anytime.',
          style: PtgText.body(15, color: Ptg.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Stay', style: PtgText.body(15, weight: 800)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              'Sign out',
              style: PtgText.body(15, weight: 800, color: Ptg.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(sessionProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider);
    final dash = ref.watch(dashboardProvider).data;
    final user = p.value?.user ?? ref.watch(sessionProvider).user;
    final hasPhoto =
        (user?.avatarUrl ?? '').isNotEmpty &&
        !user!.avatarUrl!.contains('default-avatar');
    final data = p.value;
    final canEdit = data?.hasStudent == true;
    return SafeArea(
      bottom: false,
      child: PipRefresh(
        loadingText: 'Updating your profile…',
        failed: () => ref.read(profileProvider).hasError,
        onRefresh: () async {
          ref.invalidate(profileProvider);
          try {
            await ref.read(profileProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            _Header(
              user: user,
              campus: dash?.campusLine ?? data?.campusLine,
              track: data == null || !data.hasStudent
                  ? 'Student'
                  : data.isSchool
                  ? 'School student'
                  : 'College student',
              busy: _avatarBusy,
              onAvatar: () => _avatarSheet(hasPhoto),
              onEdit: canEdit ? () => _edit(data!) : null,
            ),
            const SizedBox(height: 12),
            _Numbers(
              items: [
                (
                  '${dash?.stats.firstOrNull?.value ?? 0}',
                  'Contests',
                  widget.onOpenMine,
                ),
                (
                  '${dash?.certificates.length ?? 0}',
                  'Certificates',
                  widget.onOpenCertificates,
                ),
                ('${dash?.bestPercent ?? 0}%', 'Best score', null),
              ],
            ),
            if (data != null && data.missing.isNotEmpty) ...[
              const SizedBox(height: 12),
              _FinishCard(
                percent: data.completionPercent,
                missing: data.missing,
                onTap: canEdit ? () => _edit(data) : null,
              ),
            ],
            const SizedBox(height: 14),
            ProfileGroup(
              children: [
                ProfileRow(
                  icon: Icons.badge_rounded,
                  title: 'Passport',
                  subtitle: 'Badges, streak, XP and ranks',
                  onTap: () => Navigator.of(
                    context,
                  ).push(FadeUpRoute(builder: (_) => const PassportScreen())),
                ),
              ],
            ),
            const GroupTitle('My details'),
            if (p.isLoading && data == null)
              const Shimmer(child: Skel(h: 200, r: 22))
            else if (data == null)
              StateMessage.error(
                p.error is ApiException
                    ? p.error! as ApiException
                    : ApiException(
                        kind: ApiErrorKind.unknown,
                        message: '${p.error}',
                      ),
                onRetry: () => ref.invalidate(profileProvider),
                compact: true,
              )
            else
              ProfileGroup(children: _details(data)),
            const GroupTitle('Settings'),
            ProfileGroup(
              children: [
                ProfileRow(
                  icon: Icons.lock_rounded,
                  title: 'Account & security',
                  subtitle: 'Password, delete account',
                  onTap: () => Navigator.of(
                    context,
                  ).push(FadeUpRoute(builder: (_) => const AccountScreen())),
                ),
                ProfileRow(
                  icon: Icons.support_agent_rounded,
                  title: 'Contact support',
                  subtitle: 'Send us a message',
                  onTap: () => Navigator.of(
                    context,
                  ).push(FadeUpRoute(builder: (_) => const ContactScreen())),
                ),
              ],
            ),
            const GroupTitle('About'),
            const HelpSection(),
            const SizedBox(height: 22),
            // Apart from everything else, so it is not tapped by mistake.
            TextButton.icon(
              onPressed: _signOut,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Ptg.line, width: 1.5),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, color: Ptg.dangerDark),
              label: Text(
                'Sign out',
                style: PtgText.body(15.5, weight: 850, color: Ptg.dangerDark),
              ),
            ),
            const VersionLine(),
          ],
        ),
      ),
    );
  }

  List<Widget> _details(ProfileData d) {
    final account = DetailsRow(
      icon: Icons.person_rounded,
      title: 'Account',
      summary: d.user.email ?? d.user.phone ?? '',
      items: [
        ('Name', d.user.name),
        ('Email', d.user.email),
        ('Mobile', d.user.phone),
        ('WhatsApp', asStr(d.student['whatsapp'])),
      ],
    );
    if (!d.hasStudent) return [account];

    final location = [
      d.name('city'),
      d.name('state'),
      d.name('country'),
    ].whereType<String>().join(', ');
    final dob = asStr(d.student['date_of_birth']);
    final date = dob == null ? null : DateTime.tryParse(dob);
    final gender = asStr(d.student['gender']);

    return [
      account,
      DetailsRow(
        icon: Icons.school_rounded,
        title: 'Campus',
        summary:
            (d.isSchool ? d.name('school') : d.name('college')) ??
            asStr(d.student['campus_name']) ??
            '',
        items: d.isSchool
            ? [
                ('School', d.name('school')),
                ('Board', d.name('board')),
                ('Class', d.name('grade')),
                ('Medium', d.name('medium')),
                ('Location', location),
              ]
            : [
                ('College', d.name('college')),
                ('University', asStr(d.student['university_name'])),
                ('Level', d.name('degree_level')),
                ('Degree', d.name('degree')),
                ('Major', d.name('major')),
                ('Semester', d.name('semester')),
                ('Location', location),
              ],
      ),
      DetailsRow(
        icon: Icons.badge_rounded,
        title: 'Personal',
        summary: d.missing.isEmpty ? 'Complete' : '${d.missing.length} missing',
        items: [
          (
            'Gender',
            gender == null || gender.isEmpty
                ? null
                : gender[0].toUpperCase() + gender.substring(1),
          ),
          (
            'Date of birth',
            date == null ? dob : DateFormat('d MMM y').format(date),
          ),
          ('Address', asStr(d.student['address'])),
          ('Pincode', asStr(d.student['pincode'])),
        ],
      ),
    ];
  }
}

/// Photo, name, campus and the way to edit.
class _Header extends StatelessWidget {
  const _Header({
    required this.user,
    required this.campus,
    required this.track,
    required this.busy,
    required this.onAvatar,
    required this.onEdit,
  });
  final AuthUser? user;
  final String? campus;
  final String track;
  final bool busy;
  final VoidCallback onAvatar;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Ptg.navyDeep, Ptg.navy, Color(0xFF0D3552)],
      ),
    ),
    child: Column(
      children: [
        Semantics(
          button: true,
          label: 'Change profile photo',
          child: Pressable(
            onTap: onAvatar,
            child: SizedBox(
              width: 104,
              height: 104,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Ptg.teal, width: 3),
                    ),
                  ),
                  ClipOval(
                    child: SizedBox(
                      width: 92,
                      height: 92,
                      child: NetImage(
                        user?.avatarUrl,
                        fallback: Container(
                          color: Ptg.tintTeal,
                          alignment: Alignment.center,
                          child: Text(
                            user?.initials ?? '?',
                            style: PtgText.display(30, color: Ptg.tealDark),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Ptg.orange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Ptg.navy, width: 2.5),
                      ),
                      child: busy
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Ptg.navy,
                              ),
                            )
                          : const Icon(
                              Icons.photo_camera_rounded,
                              size: 15,
                              color: Ptg.navy,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          user?.name ?? '',
          textAlign: TextAlign.center,
          style: PtgText.display(
            25,
            weight: 700,
            color: Colors.white,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Ptg.teal.withValues(alpha: .3),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            track,
            style: PtgText.body(12.5, weight: 800, color: Ptg.tealLight),
          ),
        ),
        if ((campus ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            campus!,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: PtgText.body(
              12.5,
              weight: 700,
              color: Colors.white.withValues(alpha: .72),
              height: 1.35,
            ),
          ),
        ],
        const SizedBox(height: 16),
        ChunkyButton(
          label: 'Edit profile',
          icon: Icons.edit_rounded,
          height: 48,
          onPressed: onEdit,
        ),
      ],
    ),
  );
}

/// Contests, certificates and best score; the first two open their tabs.
class _Numbers extends StatelessWidget {
  const _Numbers({required this.items});
  final List<(String, String, VoidCallback?)> items;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const VerticalDivider(width: 1, color: Ptg.line),
            Expanded(
              child: InkWell(
                onTap: items[i].$3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 13,
                  ),
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          items[i].$1,
                          style: PtgText.display(23, weight: 700),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          items[i].$2,
                          style: PtgText.body(
                            12,
                            weight: 800,
                            color: Ptg.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// How much of the profile is filled, and what is left.
class _FinishCard extends StatelessWidget {
  const _FinishCard({
    required this.percent,
    required this.missing,
    required this.onTap,
  });
  final int percent;
  final List<String> missing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    scale: .99,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Ptg.tintOrange,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Finish your profile',
                  style: PtgText.display(18, weight: 700),
                ),
              ),
              Text(
                '$percent%',
                style: PtgText.display(18, color: Ptg.orangeDark),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1),
              minHeight: 9,
              backgroundColor: Colors.white,
              color: Ptg.orange,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in missing)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '+ $item',
                    style: PtgText.body(
                      12.5,
                      weight: 800,
                      color: Ptg.orangeDark,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
