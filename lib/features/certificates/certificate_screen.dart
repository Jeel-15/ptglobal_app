import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/files.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'certificate_data.dart';

/// `data` of GET /certificates/{uuid}: the public record behind a certificate.
final certificateProvider = FutureProvider.autoDispose
    .family<CertificateRecord, String>(
      (ref, uuid) async => CertificateRecord.fromJson(
        (await ref.read(apiProvider).get('/certificates/$uuid')).data,
      ),
      retry: (_, _) => null,
    );

/// The website's "View" and "Verify" pages in one screen, inside the app.
class CertificateScreen extends ConsumerStatefulWidget {
  const CertificateScreen({super.key, required this.uuid});
  final String uuid;

  @override
  ConsumerState<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends ConsumerState<CertificateScreen> {
  bool _busy = false;

  void _toast(String m) => showToast(context, m);

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await openApiFile(
      ref,
      '/certificates/${widget.uuid}/download',
      'certificate-${widget.uuid}.pdf',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) _toast(err);
  }

  Future<void> _copy(String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    Haptics.tap();
    if (mounted) _toast(done);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(certificateProvider(widget.uuid));
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Certificate', style: PtgText.display(22, weight: 700)),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, color: Ptg.navy),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: data.when(
        loading: () => const Shimmer(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              children: [
                Skel(h: 170, r: 24),
                SizedBox(height: 14),
                Skel(h: 220, r: 24),
              ],
            ),
          ),
        ),
        error: (e, _) => StateMessage.error(
          e is ApiException
              ? e
              : ApiException(kind: ApiErrorKind.unknown, message: '$e'),
          onRetry: () => ref.invalidate(certificateProvider(widget.uuid)),
        ),
        data: _body,
      ),
    );
  }

  Widget _body(CertificateRecord c) {
    final code = c.shortCode;
    final link = c.verifyUrl;
    final scores = c.scoreRows;
    final ranks = c.rankRows;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        // Who and what.
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Ptg.navy,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.workspace_premium_rounded,
                color: Ptg.orange,
                size: 44,
              ),
              const SizedBox(height: 8),
              Text(
                c.heading.toUpperCase(),
                textAlign: TextAlign.center,
                style: PtgText.display(
                  14,
                  color: Ptg.tealLight,
                  weight: 700,
                  spacing: 2,
                ),
              ),
              const SizedBox(height: 10),
              if (c.studentName != null)
                Text(
                  c.studentName!,
                  textAlign: TextAlign.center,
                  style: PtgText.display(26, color: Colors.white, weight: 700),
                ),
              const SizedBox(height: 6),
              Text(
                [c.what, c.levelName].whereType<String>().join(' · '),
                textAlign: TextAlign.center,
                style: PtgText.body(
                  15,
                  color: Colors.white.withValues(alpha: .85),
                  weight: 700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Ptg.tintTeal,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_rounded, color: Ptg.tealDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Verified: this certificate matches PTGLOBALEDU records.',
                  style: PtgText.body(13.5, color: Ptg.tealDark, weight: 800),
                ),
              ),
            ],
          ),
        ),
        if (scores.isNotEmpty) _group('Result', scores),
        if (ranks.isNotEmpty) _group('Ranks', ranks),
        _group('Details', c.detailRows),
        const SizedBox(height: 18),
        ChunkyButton(
          label: 'Download PDF',
          icon: Icons.download_rounded,
          loading: _busy,
          onPressed: _download,
        ),
        if (code != null) ...[
          const SizedBox(height: 12),
          ChunkyButton.secondary(
            label: 'Copy code',
            icon: Icons.copy_rounded,
            height: 50,
            onPressed: () => _copy(code, 'Certificate code copied'),
          ),
        ],
        if (link != null)
          TextButton(
            onPressed: () => _copy(link, 'Verification link copied'),
            child: Text(
              'Copy verification link to share',
              textAlign: TextAlign.center,
              style: PtgText.body(14, weight: 800, color: Ptg.tealDark),
            ),
          ),
      ],
    );
  }

  /// A titled card of label / value rows.
  Widget _group(String title, List<(String, String)> rows) => rows.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PtgText.display(18, weight: 700)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Ptg.line, width: 1.5),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: i == 0
                              ? null
                              : const Border(top: BorderSide(color: Ptg.line)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                rows[i].$1,
                                style: PtgText.body(
                                  13.5,
                                  color: Ptg.muted,
                                  weight: 800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: Text(
                                rows[i].$2,
                                textAlign: TextAlign.right,
                                style: PtgText.body(14.5, weight: 800),
                              ),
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
}
