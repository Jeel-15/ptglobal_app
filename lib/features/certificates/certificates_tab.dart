import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/files.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/pip.dart';
import '../../core/pip_refresh.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'certificate_data.dart';
import '../home/data/dashboard.dart';
import 'certificate_screen.dart';

Future<String?> downloadCertificate(WidgetRef ref, CertItem c) => openApiFile(
  ref,
  '/certificates/${c.uuid}/download',
  'certificate-${c.uuid}.pdf',
);

/// Certificates (web: my/profile/certificates).
class CertificatesTab extends ConsumerWidget {
  const CertificatesTab({super.key, required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(dashboardProvider);
    final n = ref.read(dashboardProvider.notifier);
    final d = s.data;
    Widget body;
    if (d == null && s.loading) {
      body = Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: const [
            Skel(h: 120, r: 24),
            SizedBox(height: 14),
            Skel(h: 120, r: 24),
          ],
        ),
      );
    } else if (d == null) {
      body = StateMessage.error(s.error!, onRetry: n.refresh);
    } else if (d.certificates.isEmpty) {
      body = ListView(
        children: [
          const SizedBox(height: 24),
          const StateMessage(
            title: 'No certificates yet',
            body:
                'Pass quiz levels and wait for results to unlock certificates here.',
            mood: PipMood.hello,
          ),
          Center(
            child: SizedBox(
              width: 220,
              child: ChunkyButton(
                label: 'Browse contests',
                height: 50,
                onPressed: onBrowse,
              ),
            ),
          ),
        ],
      );
    } else {
      body = PipRefresh(
        loadingText: 'Checking certificates…',
        failed: () => ref.read(dashboardProvider).error != null,
        onRefresh: n.refresh,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          itemCount: d.certificates.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (_, i) => _CertCard(c: d.certificates[i]),
        ),
      );
    }
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(
              'Certificates',
              style: PtgText.display(30, weight: 700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'Issued certificates you can view or download.',
              style: PtgText.body(14.5, color: Ptg.muted, weight: 700),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _CertCard extends ConsumerStatefulWidget {
  const _CertCard({required this.c});
  final CertItem c;

  @override
  ConsumerState<_CertCard> createState() => _CertCardState();
}

class _CertCardState extends ConsumerState<_CertCard> {
  bool _busy = false;

  void _toast(String m) => showToast(context, m);

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await downloadCertificate(ref, widget.c);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      _toast(err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    String? date;
    if (c.issuedAt != null) {
      final dt = DateTime.tryParse(c.issuedAt!);
      if (dt != null) date = DateFormat('d MMM y').format(dt.toLocal());
    }
    // Titles read "Excellence — <contest>": show the award once, as a badge,
    // and the contest name once, as the headline.
    final dash = c.title.indexOf(' — ');
    final award = dash > 0 ? c.title.substring(0, dash) : 'Certificate';
    final headline =
        c.contest ?? (dash > 0 ? c.title.substring(dash + 3) : c.title);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Ptg.line, width: 1.5),
        boxShadow: const [BoxShadow(color: Ptg.line, offset: Offset(0, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: c.available ? Ptg.tintOrange : Ptg.tintNavy,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  color: c.available ? Ptg.orangeDark : Ptg.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    award.toUpperCase(),
                    style: PtgText.display(
                      14,
                      color: c.available ? Ptg.orangeDark : Ptg.muted,
                      weight: 700,
                      spacing: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, c.available ? 8 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(headline, style: PtgText.display(19, weight: 700)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    if (c.level != null) _meta(Icons.stairs_rounded, c.level!),
                    if (date != null)
                      _meta(Icons.event_rounded, 'Issued $date'),
                  ],
                ),
                const SizedBox(height: 16),
                if (!c.available)
                  Row(
                    children: [
                      const Icon(
                        Icons.hourglass_top_rounded,
                        size: 18,
                        color: Ptg.muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Available after results are published.',
                          style: PtgText.body(
                            13.5,
                            color: Ptg.muted,
                            weight: 800,
                          ),
                        ),
                      ),
                    ],
                  )
                else ...[
                  ChunkyButton(
                    label: 'View certificate',
                    icon: Icons.visibility_rounded,
                    height: 48,
                    onPressed: () => Navigator.of(context).push(
                      FadeUpRoute(
                        builder: (_) => CertificateScreen(uuid: c.uuid),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: _busy ? null : _download,
                    icon: const Icon(
                      Icons.download_rounded,
                      color: Ptg.tealDark,
                    ),
                    label: Text(
                      _busy ? 'Downloading…' : 'Download PDF',
                      style: PtgText.body(
                        14.5,
                        weight: 800,
                        color: Ptg.tealDark,
                      ),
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

  Widget _meta(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: Ptg.muted),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: PtgText.body(13.5, color: Ptg.muted, weight: 800),
        ),
      ),
    ],
  );
}

/// Public certificate check by code (`GET /certificates/lookup?code=`), the
/// same as the website's "Verify certificate" page.
Future<void> showVerifySheet(BuildContext context, WidgetRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _VerifySheet(),
    );

class _VerifySheet extends ConsumerStatefulWidget {
  const _VerifySheet();

  @override
  ConsumerState<_VerifySheet> createState() => _VerifySheetState();
}

class _VerifySheetState extends ConsumerState<_VerifySheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _err;
  CertificateRecord? _res;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _err = null;
      _res = null;
    });
    try {
      final r = await ref
          .read(apiProvider)
          .get('/certificates/lookup', query: {'code': code});
      if (!mounted) return;
      setState(() {
        _res = CertificateRecord.fromJson(r.data);
        _busy = false;
      });
      Haptics.success();
    } on ApiException catch (e) {
      if (!mounted) return;
      Haptics.error();
      setState(() {
        _err = e.kind == ApiErrorKind.notFound
            ? 'No certificate found for that code.'
            : e.friendly;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = _res;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Verify a certificate',
                style: PtgText.display(22, weight: 700),
              ),
              const SizedBox(height: 6),
              Text(
                'Enter the code printed on the certificate to confirm it is genuine.',
                style: PtgText.body(14, color: Ptg.muted, weight: 700),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _check(),
                style: PtgText.body(16, weight: 800),
                decoration: InputDecoration(
                  hintText: 'Certificate code',
                  filled: true,
                  fillColor: Ptg.tintNavy,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ChunkyButton(
                label: 'Verify',
                height: 50,
                loading: _busy,
                onPressed: _check,
              ),
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _err!,
                    style: PtgText.body(14, color: Ptg.danger, weight: 800),
                  ),
                ),
              if (res != null)
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Ptg.tintTeal,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.verified_rounded,
                            color: Ptg.tealDark,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Genuine certificate',
                            style: PtgText.display(18, color: Ptg.tealDark),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (final r in [
                        ('Awarded to', res.studentName),
                        ('Contest', res.contestName),
                        ('Level', res.levelName),
                        ('Campus', res.campus),
                        (
                          'Score',
                          res.percent == null ? null : '${res.percent}%',
                        ),
                        ('Issued', res.issuedLabel ?? res.issuedAt),
                      ])
                        if (r.$2 != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${r.$1}: ',
                                    style: PtgText.body(
                                      13.5,
                                      color: Ptg.muted,
                                      weight: 800,
                                    ),
                                  ),
                                  TextSpan(
                                    text: r.$2,
                                    style: PtgText.body(14, weight: 850),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
