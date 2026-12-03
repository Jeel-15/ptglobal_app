import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/session/auth_models.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';

/// Small heading above a group of rows.
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Text(text, style: PtgText.display(18, weight: 700)),
  );
}

/// White card holding rows, separated by hairlines.
class ProfileGroup extends StatelessWidget {
  const ProfileGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 66, color: Ptg.line),
          children[i],
        ],
      ],
    ),
  );
}

/// Icon badge, title, optional one-line summary and a trailing mark.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.tint = Ptg.tintTeal,
    this.color = Ptg.tealDark,
    this.trailing = Icons.chevron_right_rounded,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color tint;
  final Color color;
  final IconData trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () {
      Haptics.tap();
      onTap();
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PtgText.body(15.5, weight: 850)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(trailing, color: Ptg.muted),
        ],
      ),
    ),
  );
}

/// A row that opens in place to show label / value details.
class DetailsRow extends StatefulWidget {
  const DetailsRow({
    super.key,
    required this.icon,
    required this.title,
    required this.summary,
    required this.items,
  });
  final IconData icon;
  final String title;
  final String summary;
  final List<(String, String?)> items;

  @override
  State<DetailsRow> createState() => _DetailsRowState();
}

class _DetailsRowState extends State<DetailsRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final details = !_open ? const SizedBox(width: double.infinity) : _items();
    return Column(
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: ProfileRow(
            icon: widget.icon,
            title: widget.title,
            subtitle: _open ? null : widget.summary,
            trailing: _open
                ? Icons.expand_less_rounded
                : Icons.expand_more_rounded,
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        // AnimatedSize cannot run with a zero duration, so with animations off
        // the details simply appear.
        if (still)
          details
        else
          AnimatedSize(
            duration: Ptg.base,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: details,
          ),
      ],
    );
  }

  Widget _items() => Padding(
    padding: const EdgeInsets.fromLTRB(66, 0, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in widget.items)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: PtgText.body(12, color: Ptg.muted, weight: 800),
                ),
                Text(
                  (value ?? '').isEmpty ? 'Not added' : value!,
                  style: PtgText.body(
                    15,
                    weight: 800,
                    height: 1.3,
                    color: (value ?? '').isEmpty ? Ptg.muted : Ptg.navy,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Profile card at the top of a profile: photo (tap to change), name, a role
/// pill, the campus and the Edit button.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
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

/// "Sign out?" confirmation, then the session ends. One dialog for every shell.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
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
