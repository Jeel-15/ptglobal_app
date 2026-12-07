import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'campus_form_screen.dart';
import 'campuses_data.dart';

/// One school or college, as the website shows it, with Edit when the role
/// may change it.
class CampusDetailScreen extends ConsumerStatefulWidget {
  const CampusDetailScreen({super.key, required this.kind, required this.id});
  final CampusKind kind;
  final int id;

  @override
  ConsumerState<CampusDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<CampusDetailScreen> {
  (CampusKind, int) get _key => (widget.kind, widget.id);
  String get _noun => widget.kind == 'school' ? 'school' : 'college';

  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CampusFormScreen(kind: widget.kind, id: widget.id),
      ),
    );
    if (mounted) ref.invalidate(campusDetailProvider(_key));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(campusDetailProvider(_key));
    final d = async.value;
    return Scaffold(
      appBar: d == null
          ? AppBar(title: Text(widget.kind == 'school' ? 'School' : 'College'))
          : null,
      body: AsyncView<CampusDetail>(
        value: async,
        data: _body,
        errorText: 'Could not load this $_noun.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(campusDetailProvider(_key)),
      ),
    );
  }

  Widget _body(CampusDetail d) {
    final r = d.row;
    final tone = switch (r.approval) {
      1 => AdmTone.ok,
      2 => AdmTone.bad,
      _ => AdmTone.warn,
    };
    final phone = d.phone ?? '';
    final email = d.email ?? '';
    final site = d.website ?? '';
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
      if (site.isNotEmpty)
        AdmAction(
          icon: Icons.language_rounded,
          label: 'Website',
          onTap: () => launchUrl(
            Uri.parse(site.startsWith('http') ? site : 'https://$site'),
            mode: LaunchMode.externalApplication,
          ),
        ),
    ];
    return RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () async {
        ref.invalidate(campusDetailProvider(_key));
        await ref.read(campusDetailProvider(_key).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          AdmHero(
            title: widget.kind == 'school' ? 'School' : 'College',
            bottom: 22,
            actions: [
              if (d.can.edit)
                IconButton(
                  tooltip: 'Edit $_noun',
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: _edit,
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                children: [
                  AdmAvatar(r.name, size: 84, ring: true),
                  const SizedBox(height: 10),
                  Text(
                    r.name,
                    textAlign: TextAlign.center,
                    style: AdmText.hero(),
                  ),
                  if (r.place.isNotEmpty)
                    Text(
                      r.place,
                      textAlign: TextAlign.center,
                      style: AdmText.small(Adm.onNavySoft),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      AdmBadge(r.approvalLabel, tone: tone),
                      AdmBadge(r.sourceLabel),
                      if (!r.active) const AdmBadge('Inactive'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  AdmReveal(
                    child: AdmPanel(
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final a in actions) Expanded(child: a),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const AdmHeading('Campus'),
                AdmReveal(
                  order: 1,
                  child: AdmPanel(
                    divided: true,
                    children: [
                      if ((r.code ?? '').isNotEmpty)
                        AdmDetail(
                          icon: Icons.tag_rounded,
                          label: 'Code',
                          value: r.code!,
                        ),
                      if (d.boards.isNotEmpty)
                        AdmDetail(
                          icon: Icons.menu_book_rounded,
                          label: 'Board',
                          value: d.boards.join(', '),
                        ),
                      if ((d.university ?? '').isNotEmpty)
                        AdmDetail(
                          icon: Icons.account_balance_rounded,
                          label: 'University',
                          value: d.university!,
                        ),
                      AdmDetail(
                        icon: Icons.groups_rounded,
                        label: 'Students',
                        value: '${d.students}',
                      ),
                      AdmDetail(
                        icon: Icons.badge_rounded,
                        label: 'Staff',
                        value: '${d.members}',
                      ),
                    ],
                  ),
                ),
                const AdmHeading('Address'),
                AdmReveal(
                  order: 2,
                  child: AdmPanel(
                    divided: true,
                    children: [
                      AdmDetail(
                        icon: Icons.home_rounded,
                        label: 'Address',
                        value: _or(d.address),
                      ),
                      AdmDetail(
                        icon: Icons.place_rounded,
                        label: 'City, state',
                        value: _or(r.place),
                      ),
                      AdmDetail(
                        icon: Icons.pin_drop_rounded,
                        label: 'Pincode',
                        value: _or(d.pincode),
                      ),
                    ],
                  ),
                ),
                if (d.owner != null) ...[
                  const AdmHeading('Owner'),
                  AdmReveal(
                    order: 3,
                    child: AdmPanel(
                      divided: true,
                      children: [
                        AdmDetail(
                          icon: Icons.person_rounded,
                          label: 'Name',
                          value: d.owner!.name,
                        ),
                        AdmDetail(
                          icon: Icons.mail_rounded,
                          label: 'Email',
                          value: _or(d.owner!.email),
                        ),
                        AdmDetail(
                          icon: Icons.phone_rounded,
                          label: 'Phone',
                          value: _or(d.owner!.phone),
                        ),
                      ],
                    ),
                  ),
                ],
                if ((d.remarks ?? '').isNotEmpty) ...[
                  const AdmHeading('Remarks'),
                  AdmReveal(
                    order: 4,
                    child: AdmPanel(
                      divided: true,
                      children: [
                        AdmDetail(
                          icon: Icons.chat_bubble_rounded,
                          label: 'Reason given',
                          value: d.remarks!,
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
  }

  static String _or(String? v) => (v ?? '').trim().isEmpty ? '—' : v!;
}
