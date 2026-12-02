import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback.dart';
import '../../core/files.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../certificates/certificate_screen.dart';
import 'assessment_data.dart';
import 'assessment_detail_screen.dart';
import 'assessment_models.dart';
import 'assessment_widgets.dart';

/// The website's assessment result: marks at once, the academic health report,
/// and the certificate.
class AssessmentResultScreen extends ConsumerStatefulWidget {
  const AssessmentResultScreen({
    super.key,
    required this.assessment,
    required this.attempt,
  });
  final String assessment;
  final String attempt;

  @override
  ConsumerState<AssessmentResultScreen> createState() => _ResultState();
}

class _ResultState extends ConsumerState<AssessmentResultScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _healthPdf() async {
    setState(() => _busy = true);
    final error = await openApiFile(
      ref,
      '/assessments/${widget.assessment}/health.pdf',
      'health-report-${widget.assessment}.pdf',
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = (assessment: widget.assessment, attempt: widget.attempt);
    final async = ref.watch(assessmentResultProvider(id));
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Result', style: PtgText.display(22, weight: 700)),
      ),
      body: AsyncView(
        value: async,
        data: _body,
        errorText: 'Could not load the result.',
        onRetry: () => ref.invalidate(assessmentResultProvider(id)),
      ),
    );
  }

  Widget _body(AssessmentResult r) {
    final health = r.health;
    final effective = r.effective;
    final certificate = r.certificateUuid;
    final note = PtgText.body(13.5, color: Ptg.muted, weight: 700);
    final text = PtgText.body(14.5, weight: 700);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(r.scopeLabel, style: note),
        Text('${trimNum(r.percent)}%', style: PtgText.display(40, weight: 700)),
        Text('score ${trimNum(r.score)} / ${trimNum(r.maxScore)}', style: text),
        const SizedBox(height: 14),
        InfoCard(
          tint: Ptg.tintTeal,
          children: [
            PairRow('Marks', '${trimNum(r.score)} / ${trimNum(r.maxScore)}'),
            PairRow('Percent', '${trimNum(r.percent)}%'),
            PairRow('Time taken', r.timeTaken),
            PairRow(
              'Result',
              r.passed == null
                  ? '—'
                  : r.passed!
                  ? 'Pass'
                  : 'Not passed',
            ),
          ],
        ),
        if (health != null) ..._health(health, text),
        if (effective != null)
          InfoCard(
            title: 'Effective score (${effective.strategy})',
            children: [
              Text(
                'Across ${effective.attempts} attempt(s): '
                '${trimNum(effective.score)} / '
                '${trimNum(effective.maxScore)} '
                '(${trimNum(effective.percent)}%).'
                '${effective.passed == null
                    ? ''
                    : effective.passed!
                    ? ' Counts as pass.'
                    : ' Counts as not passed.'}',
                style: text,
              ),
            ],
          ),
        InfoCard(
          children: [
            Text(
              'Attempt #${r.number}.'
              '${r.passPercentage == null ? '' : ' Pass mark ${trimNum(r.passPercentage)}%.'}'
              ' Accuracy ${trimNum(r.accuracy)}%.'
              ' You can try again from the assessment page.',
              style: text,
            ),
          ],
        ),
        if (health != null) ...[
          ChunkyButton(
            label: 'Download health report',
            icon: Icons.download_rounded,
            height: 52,
            loading: _busy,
            onPressed: _healthPdf,
          ),
          const SizedBox(height: 10),
        ],
        if (certificate != null) ...[
          ChunkyButton.secondary(
            label: 'View certificate',
            icon: Icons.workspace_premium_rounded,
            height: 48,
            onPressed: () => Navigator.of(context).push(
              FadeUpRoute(builder: (_) => CertificateScreen(uuid: certificate)),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_error != null)
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: PtgText.body(14, color: Ptg.danger, weight: 800),
          ),
      ],
    );
  }

  List<Widget> _health(HealthReport h, TextStyle text) {
    final next = h.next;
    return [
      InfoCard(
        title: 'Academic health',
        tint: Ptg.tintOrange,
        children: [
          for (var i = 0; i < h.summary.length; i++)
            PairRow(h.summary[i].$1, h.summary[i].$2, strong: i == 0),
        ],
      ),
      for (final t in h.tables)
        InfoCard(
          title: t.title,
          children: [for (final row in t.rows) PairRow(row.$1, row.$2)],
        ),
      if (h.timeText != null)
        InfoCard(
          title: 'Time',
          children: [Text(h.timeText!, style: text)],
        ),
      if (h.trend.isNotEmpty)
        InfoCard(
          title: 'Performance trend (overall · health)',
          children: [
            for (final p in h.trend)
              PairRow(p.label, p.value, strong: p.current),
          ],
        ),
      if (h.gaps.isNotEmpty)
        InfoCard(
          title: 'Learning gaps',
          children: [
            for (final g in h.gaps)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(g, style: text),
              ),
          ],
        ),
      if (next != null)
        InfoCard(
          title: 'Next assessment',
          children: [
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => Navigator.of(context).push(
                FadeUpRoute(
                  builder: (_) => AssessmentDetailScreen(uuid: next.uuid),
                ),
              ),
              child: Text(
                '${next.title}${next.type != null ? ' (${next.type})' : ''}',
              ),
            ),
          ],
        ),
    ];
  }
}
