import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/feedback.dart';
import '../../core/files.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../certificates/certificate_screen.dart';
import '../quiz/quiz_player_screen.dart';
import 'assessment_data.dart';
import 'assessment_models.dart';
import 'assessment_result_screen.dart';
import 'assessment_widgets.dart';
import '../../core/util/plural.dart';

/// The website's assessment page: instructions, reading materials, effective
/// score, past attempts and Start / Resume / Try again.
class AssessmentDetailScreen extends ConsumerStatefulWidget {
  const AssessmentDetailScreen({super.key, required this.uuid});
  final String uuid;

  @override
  ConsumerState<AssessmentDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<AssessmentDetailScreen> {
  String? _error;

  Future<void> _start(AssessmentDetail d) async {
    final uuid = widget.uuid;
    await Navigator.of(context).push(
      FadeUpRoute(
        builder: (_) => QuizPlayerScreen(
          contestUuid: uuid,
          levelId: 0,
          levelName: d.title.isEmpty ? 'Assessment' : d.title,
          repository: AssessmentQuizRepository(ref.read(apiProvider)),
          resultBuilder: (attempt) =>
              AssessmentResultScreen(assessment: uuid, attempt: attempt),
        ),
      ),
    );
    if (mounted) ref.invalidate(assessmentProvider(uuid));
  }

  Future<void> _material(ReadingMaterial m) async {
    final link = m.externalUrl;
    if (link != null) {
      await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      return;
    }
    final error = await openApiFile(
      ref,
      '/assessments/${widget.uuid}/reading/${m.id}',
      m.fileName ?? 'reading.pdf',
    );
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(assessmentProvider(widget.uuid));
    final d = async.value;
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Assessment', style: PtgText.display(22, weight: 700)),
      ),
      body: AsyncView(
        value: async,
        data: _body,
        errorText: 'Could not load this assessment.',
        onRetry: () => ref.invalidate(assessmentProvider(widget.uuid)),
      ),
      bottomNavigationBar: d == null || !d.eligible
          ? null
          : Material(
              color: Colors.white,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                  child: ChunkyButton(
                    label: d.startLabel,
                    height: 52,
                    onPressed: () => _start(d),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _body(AssessmentDetail d) {
    final note = PtgText.body(13.5, color: Ptg.muted, weight: 700);
    final text = PtgText.body(15, weight: 700);
    final minutes = d.durationMinutes;
    final effective = d.effective;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(
          d.type,
          style: PtgText.body(12.5, weight: 900, color: Ptg.tealDark),
        ),
        Text(d.title, style: PtgText.display(26, weight: 700)),
        Text(d.scope, style: note),
        const SizedBox(height: 14),
        InfoCard(
          children: [
            PairRow('Questions', '${d.questions}'),
            PairRow('Time', minutes > 0 ? '$minutes minutes' : 'Untimed'),
            if (d.passPercentage != null)
              PairRow('Pass mark', '${trimNum(d.passPercentage)}%'),
          ],
        ),
        if (!d.eligible)
          InfoCard(
            tint: Ptg.tintOrange,
            children: [Text(d.notEligibleReason, style: text)],
          )
        else if (d.hasOpenAttempt)
          InfoCard(
            tint: Ptg.tintOrange,
            children: [
              Text(
                'You have an attempt in progress'
                '${d.openAttemptTimed ? ' — the timer is running.' : '.'}',
                style: text,
              ),
            ],
          )
        else if (minutes > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'The $minutes-minute timer starts when you press Start.',
              style: note,
            ),
          ),
        if (d.instructions != null)
          InfoCard(
            title: 'Instructions',
            children: [Text(d.instructions!, style: text)],
          ),
        if (d.materials.isNotEmpty)
          InfoCard(
            title: 'Reading materials',
            children: [
              for (final m in d.materials)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    m.externalUrl != null
                        ? Icons.link_rounded
                        : Icons.description_rounded,
                    color: Ptg.tealDark,
                  ),
                  title: Text(m.title, style: text),
                  subtitle: Text(m.kind, style: note),
                  onTap: () => _material(m),
                ),
              if (_error != null)
                Text(_error!, style: PtgText.body(13, color: Ptg.danger)),
            ],
          ),
        if (effective != null)
          InfoCard(
            title: 'Effective score (${effective.strategy})',
            children: [
              Text(
                '${trimNum(effective.score)} / '
                '${trimNum(effective.maxScore)} '
                '(${trimNum(effective.percent)}%) · '
                '${plural(effective.attempts, 'attempt')}',
                style: text,
              ),
            ],
          ),
        if (d.history.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Your attempts', style: PtgText.display(19, weight: 700)),
          const SizedBox(height: 8),
          for (final a in d.history) _attempt(a, text, note),
        ],
      ],
    );
  }

  Widget _attempt(AttemptRow a, TextStyle text, TextStyle note) {
    final certificate = a.certificateUuid;
    return InfoCard(
      children: [
        Text(
          '#${a.number} · ${trimNum(a.score)} / '
          '${trimNum(a.maxScore)} (${trimNum(a.percent)}%)'
          '${a.passed == null
              ? ''
              : a.passed!
              ? ' · Pass'
              : ' · Not passed'}',
          style: text,
        ),
        Text('${a.submittedAt} · ${a.timeTaken}', style: note),
        Wrap(
          spacing: 6,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).push(
                FadeUpRoute(
                  builder: (_) => AssessmentResultScreen(
                    assessment: widget.uuid,
                    attempt: a.uuid,
                  ),
                ),
              ),
              child: const Text('Result'),
            ),
            if (certificate != null)
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  FadeUpRoute(
                    builder: (_) => CertificateScreen(uuid: certificate),
                  ),
                ),
                child: const Text('Certificate'),
              ),
          ],
        ),
      ],
    );
  }
}
