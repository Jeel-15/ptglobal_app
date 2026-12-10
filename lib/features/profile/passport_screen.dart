import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import 'passport_data.dart';
import '../../core/util/plural.dart';

/// `GET /passport`: the same data as the website's Passport tab.
final passportProvider = FutureProvider.autoDispose<Passport>(
  (ref) async =>
      Passport.fromJson((await ref.watch(apiProvider).get('/passport')).data),
  retry: (_, _) => null,
);

class PassportScreen extends ConsumerWidget {
  const PassportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(passportProvider);
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Passport', style: PtgText.display(22, weight: 700)),
      ),
      body: AsyncView(
        value: async,
        errorText: 'Could not load your passport.',
        onRetry: () => ref.invalidate(passportProvider),
        data: (d) => RefreshIndicator(
          color: Ptg.teal,
          onRefresh: () => ref.refresh(passportProvider.future),
          child: _Body(d),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.d);
  final Passport d;

  @override
  Widget build(BuildContext context) {
    final level = d.level;
    final badges = d.badges;
    final skills = d.competencies;
    final ranks = d.ranks;
    final note = PtgText.body(14, color: Ptg.muted, weight: 700);
    final line = PtgText.body(15, weight: 800);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(
          'Badges, learning streak, and XP from submitted assessments and contests.',
          style: note,
        ),
        const SizedBox(height: 14),
        _Card([
          Text(level ?? 'Passport', style: PtgText.display(24, weight: 700)),
          const SizedBox(height: 4),
          Text(d.progressLabel, style: line),
          Text(
            'Streak ${plural(d.streak, 'day')}. '
            'Longest ${d.longest}.',
            style: note,
          ),
        ], tint: Ptg.tintOrange),
        _Card([
          Text('Competencies', style: PtgText.display(19, weight: 700)),
          for (final s in skills) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(s.name, style: line)),
                Text(s.percentLabel, style: line),
              ],
            ),
            const SizedBox(height: 4),
            Text('${s.band} (${s.correct}/${s.attempted})', style: note),
          ],
        ]),
        _Card([
          Text('Badges', style: PtgText.display(19, weight: 700)),
          const SizedBox(height: 8),
          if (badges.isEmpty)
            Text(
              'No badges yet. Correct answers in a competency unlock Bronze, '
              'then Silver, Gold, and Master.',
              style: note,
            ),
          for (final b in badges)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: Ptg.orangeDark,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(b.name, style: line)),
                  Flexible(child: Text(b.awarded, style: note)),
                ],
              ),
            ),
        ]),
        if (ranks.isNotEmpty)
          _Card([
            Text('Leaderboards', style: PtgText.display(19, weight: 700)),
            for (final r in ranks)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(r.scope, style: line)),
                    Flexible(
                      child: Text(
                        r.label,
                        textAlign: TextAlign.end,
                        style: note,
                      ),
                    ),
                  ],
                ),
              ),
          ]),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.children, {this.tint = Colors.white});
  final List<Widget> children;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}
