import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/feedback.dart';
import '../../../core/util/json.dart';
import '../contests/contests_data.dart';
import '../contests/jury_entries_screen.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';

/// A juror's home: the contests they judge, how many entries are theirs and
/// how many are still to score. Tap one to score its entries.
class JuryDeskTab extends ConsumerWidget {
  const JuryDeskTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(juryDeskProvider);
    final user = ref.watch(sessionProvider.select((s) => s.user));
    return Scaffold(
      body: RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top,
        onRefresh: () async {
          ref.invalidate(juryDeskProvider);
          await ref.read(juryDeskProvider.future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            AdmHero(
              title: 'Jury desk',
              subtitle: user == null ? null : 'Hello, ${user.firstName}',
              leading: const SizedBox(width: 14),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: AsyncView<Map<String, dynamic>>(
                value: async,
                errorText: 'Could not load your jury desk.',
                onRetry: () => ref.invalidate(juryDeskProvider),
                loading: const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: AdmLoading(),
                ),
                data: (d) => _Body(d),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.d);
  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final contests = asMapList(d['contests']);
    final totals = asMap(d['totals']);
    final all = asInt(totals['assigned']) ?? 0;
    final done = asInt(totals['scored']) ?? 0;
    if (contests.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 48),
        child: Text(
          'No contest has been given to you yet. When the organisers add you '
          'as a juror, it shows up here.',
          textAlign: TextAlign.center,
          style: AdmText.body(),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        AdmPanel(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(child: _Figure('${all - done}', 'To score')),
                Expanded(child: _Figure('$done', 'Scored')),
                Expanded(child: _Figure('$all', 'Given to you')),
              ],
            ),
          ],
        ),
        const AdmHeading('Your contests'),
        for (final (i, c) in contests.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AdmReveal(order: i, child: _Contest(c)),
          ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $value',
    excludeSemantics: true,
    child: Column(
      children: [
        Text(value, style: AdmText.title()),
        const SizedBox(height: 2),
        Text(label, style: AdmText.small()),
      ],
    ),
  );
}

class _Contest extends StatelessWidget {
  const _Contest(this.c);
  final Map<String, dynamic> c;

  @override
  Widget build(BuildContext context) {
    final mine = asInt(c['assigned']) ?? 0;
    final done = asInt(c['scored']) ?? 0;
    final pending = asInt(c['pending']) ?? 0;
    final open = c['allows_score'] == true;
    return AdmPanel(
      children: [
        InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => JuryEntriesScreen(
                id: asInt(c['id']) ?? 0,
                name: '${c['name']}',
                canManage: false,
                mineOnly: true,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${c['name']}', style: AdmText.strong()),
                    ),
                    if (c['results_published'] == true)
                      const AdmBadge('Results out', tone: AdmTone.ok)
                    else if (pending > 0)
                      AdmBadge('$pending to score', tone: AdmTone.info)
                    else if (mine > 0)
                      const AdmBadge('All scored', tone: AdmTone.ok),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  mine == 0
                      ? '${_cap('${c['type']}')} · no entries given to you yet'
                      : '${_cap('${c['type']}')} · $done of $mine scored',
                  style: AdmText.small(),
                ),
                if (mine > 0) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: done / mine,
                      minHeight: 6,
                      backgroundColor: Adm.line,
                      color: Adm.navy,
                    ),
                  ),
                ],
                if (!open) ...[
                  const SizedBox(height: 8),
                  Text('Scoring is not open online.', style: AdmText.small()),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _cap(String v) => v.isEmpty ? v : v[0].toUpperCase() + v.substring(1);
