import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/pip.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/dates.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../contests/data/contest_repository.dart';
import '../home/data/dashboard.dart';
import 'results_repository.dart';

ApiException _asApi(Object e) => e is ApiException
    ? e
    : ApiException(kind: ApiErrorKind.unknown, message: '$e');

String _n(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);

/// Shown after submit and from the contest page. Before publication only the
/// result date is shown (scores are hidden by the server, rule A.63).
class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({
    super.key,
    required this.contestUuid,
    required this.attemptUuid,
    required this.levelName,
    this.justSubmitted = false,
    this.autoSubmitted = false,
  });

  /// The attempt was already closed (timer ran out) when the student came back.
  final bool autoSubmitted;
  final String contestUuid;
  final String attemptUuid;
  final String levelName;
  final bool justSubmitted;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  final _pip = PipController();
  final _confetti = GlobalKey<ConfettiBurstState>();
  ResultData? _r;
  ApiException? _error;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _pip.mood = PipMood.cheer;
    _load();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(dashboardProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _pip.dispose();
    super.dispose();
  }

  /// Time taken == level duration means the server closed the attempt when the
  /// timer ran out (the student left the quiz and did not submit).
  Future<void> _checkExpiry(ResultData r) async {
    if (widget.autoSubmitted) {
      if (mounted) setState(() => _expired = true);
      return;
    }
    final secs = r.timeTakenSeconds;
    if (secs == null) return;
    try {
      final d = await ref.read(
        contestDetailProvider(widget.contestUuid).future,
      );
      for (final l in d.levels) {
        final m = l.durationMinutes;
        if (l.name == r.levelName && m != null && secs >= m * 60 - 5) {
          if (mounted) setState(() => _expired = true);
        }
      }
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await ref
          .read(resultsRepoProvider)
          .result(widget.contestUuid, widget.attemptUuid);
      if (!mounted) return;
      setState(() => _r = r);
      unawaited(_checkExpiry(r));
      _pip.mood = r.published && !r.passed ? PipMood.hello : PipMood.cheer;
      if (!r.published || r.passed) {
        Haptics.success();
        _confetti.currentState?.fire(origin: const Offset(.5, .2));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: widget.justSubmitted
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              scrolledUnderElevation: 0,
            ),
      body: Stack(
        children: [
          SafeArea(
            child: _error != null
                ? StateMessage.error(_error!, onRetry: _load)
                : r == null
                ? const Center(
                    child: CircularProgressIndicator(color: Ptg.teal),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    children: [
                      Center(child: Pip(controller: _pip, size: 170)),
                      Center(
                        child: Text(
                          !r.published
                              ? 'Submitted!'
                              : (r.passed ? 'Level passed!' : 'Good effort!'),
                          style: PtgText.display(32, weight: 700),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: Text(
                          r.levelName,
                          style: PtgText.body(
                            16,
                            color: Ptg.muted,
                            weight: 800,
                          ),
                        ),
                      ),
                      if (_expired) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Ptg.tintOrange,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.timer_off_rounded,
                                color: Ptg.orangeDark,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'The timer ran out before this attempt was submitted, so it was submitted automatically with the answers saved so far.',
                                  style: PtgText.body(
                                    14,
                                    color: Ptg.orangeDark,
                                    weight: 800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      if (!r.published)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Ptg.tintTeal,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Text(
                            'Your answers are in${r.timeLabel != null ? ' (time ${r.timeLabel})' : ''}. '
                            'Results are published on ${prettyDate(r.resultDate) ?? 'the result date'}.',
                            textAlign: TextAlign.center,
                            style: PtgText.body(
                              15,
                              color: Ptg.tealDark,
                              weight: 700,
                            ),
                          ),
                        )
                      else ...[
                        _ScoreCard(r: r),
                        if (r.ranks.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _Ranks(r.ranks),
                        ],
                        if (r.subjects.length > 1 ||
                            (r.subjects.length == 1 &&
                                r.subjects.first['subject'] != '—')) ...[
                          const SizedBox(height: 14),
                          _Subjects(r.subjects),
                        ],
                        const SizedBox(height: 18),
                        ChunkyButton(
                          label: 'Leaderboard',
                          icon: Icons.leaderboard_rounded,
                          onPressed: () => Navigator.of(context).push(
                            FadeUpRoute(
                              builder: (_) => LeaderboardScreen(
                                contestUuid: widget.contestUuid,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ChunkyButton.secondary(
                        label: 'Back to contest',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
          ),
          ConfettiBurst(key: _confetti),
        ],
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.r});
  final ResultData r;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: Ptg.line, width: 1.5),
      boxShadow: const [BoxShadow(color: Ptg.line, offset: Offset(0, 4))],
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Stat('${(r.percent ?? 0).round()}%', 'Score'),
        if (r.score != null && r.maxScore != null)
          _Stat('${_n(r.score!)}/${_n(r.maxScore!)}', 'Marks'),
        if (r.timeLabel != null) _Stat(r.timeLabel!, 'Time'),
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.v, this.l);
  final String v, l;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(v, style: PtgText.display(24, weight: 700)),
      Text(l, style: PtgText.body(13, color: Ptg.muted, weight: 800)),
    ],
  );
}

class _Ranks extends StatelessWidget {
  const _Ranks(this.ranks);
  final Map<String, int> ranks;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Ptg.tintOrange,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Wrap(
      spacing: 22,
      runSpacing: 10,
      children: [
        for (final e in ranks.entries)
          Column(
            children: [
              Text(
                '#${e.value}',
                style: PtgText.display(22, color: Ptg.orangeDark),
              ),
              Text(
                e.key[0].toUpperCase() + e.key.substring(1),
                style: PtgText.body(12.5, weight: 800, color: Ptg.orangeDark),
              ),
            ],
          ),
      ],
    ),
  );
}

class _Subjects extends StatelessWidget {
  const _Subjects(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('By subject', style: PtgText.display(18, weight: 700)),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${r['subject']}',
                    style: PtgText.body(15, weight: 700),
                  ),
                ),
                Text(
                  '${_n(asDouble(r['score']) ?? 0)}/${_n(asDouble(r['max']) ?? 0)} · ${(asDouble(r['percent']) ?? 0).round()}%',
                  style: PtgText.body(14, weight: 800, color: Ptg.tealDark),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

// -------------------------------------------------------------- leaderboard

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key, required this.contestUuid});
  final String contestUuid;

  @override
  ConsumerState<LeaderboardScreen> createState() => _LbState();
}

class _LbState extends ConsumerState<LeaderboardScreen> {
  LeaderboardData? _d;
  ApiException? _error;
  bool _loading = true;
  String _scope = 'national';
  int? _level;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ref
          .read(resultsRepoProvider)
          .leaderboard(widget.contestUuid, levelId: _level, scope: _scope);
      if (!mounted) return;
      setState(() {
        _d = d;
        _level ??= d.levelId;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).user?.name;
    final d = _d;
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Leaderboard', style: PtgText.display(22, weight: 700)),
      ),
      body: Column(
        children: [
          if (d != null) ...[
            if (d.levels.length > 1)
              _Chips(
                items: [for (final l in d.levels) (l.$1.toString(), l.$2)],
                value: '${_level ?? ''}',
                onPick: (v) {
                  _level = int.tryParse(v);
                  _load();
                },
              ),
            _Chips(
              items: [for (final e in d.scopes.entries) (e.key, e.value)],
              value: _scope,
              onPick: (v) {
                _scope = v;
                _load();
              },
            ),
          ],
          Expanded(
            child: _loading && d == null
                ? const Center(
                    child: CircularProgressIndicator(color: Ptg.teal),
                  )
                : _error != null
                ? StateMessage.error(_error!, onRetry: _load)
                : d != null && d.boards.isNotEmpty
                ? _BoardList(boards: d.boards, me: me)
                : d == null || d.rows.isEmpty
                ? const StateMessage(
                    title: 'No ranks yet',
                    body: 'Nobody is ranked for this view yet.',
                    mood: PipMood.shy,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    itemCount: d.rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _RankRow(
                      row: d.rows[i],
                      me: me != null && d.rows[i]['name'] == me,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Category boards, used by upload-contest standings and winners.
class _BoardList extends StatelessWidget {
  const _BoardList({required this.boards, this.me});
  final List<Board> boards;
  final String? me;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
    children: [
      for (final b in boards) ...[
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 10),
          child: Text(b.title, style: PtgText.display(19, weight: 700)),
        ),
        for (final r in b.rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RankRow(row: r, me: me != null && r['name'] == me),
          ),
      ],
    ],
  );
}

class _Chips extends StatelessWidget {
  const _Chips({
    required this.items,
    required this.value,
    required this.onPick,
  });
  final List<(String, String)> items;
  final String value;
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final on = items[i].$1 == value;
        return Pressable(
          onTap: () {
            Haptics.tap();
            onPick(items[i].$1);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Ptg.navy : Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? Ptg.navy : Ptg.line, width: 1.5),
            ),
            child: Text(
              items[i].$2,
              style: PtgText.body(
                13.5,
                weight: 800,
                color: on ? Colors.white : Ptg.navy,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.row, this.me = false});
  final Map<String, dynamic> row;
  final bool me;

  @override
  Widget build(BuildContext context) {
    final rank = asInt(row['rank']) ?? 0;
    final medal = switch (rank) {
      1 => const Color(0xFFFFC53D),
      2 => const Color(0xFFB8BED6),
      3 => const Color(0xFFD9925C),
      _ => Ptg.tintNavy,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: me ? Ptg.tintOrange : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: me ? Ptg.orange : Ptg.line,
          width: me ? 2 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
            child: Text('$rank', style: PtgText.display(17, weight: 700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  me ? '${row['name']} (You)' : '${row['name']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.body(15.5, weight: 850),
                ),
                Text(
                  [
                    asStr(row['campus']),
                    asStr(row['city']),
                    // Jury standings also name the state, as the website does.
                    if (row['marks'] != null) asStr(row['state']),
                  ].whereType<String>().join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(asDouble(row['percent']) ?? 0).round()}%',
                style: PtgText.display(18, weight: 700, color: Ptg.tealDark),
              ),
              if (asDouble(row['marks']) != null &&
                  asDouble(row['max_score']) != null)
                Text(
                  '${_n(asDouble(row['marks'])!)}/${_n(asDouble(row['max_score'])!)}',
                  style: PtgText.body(11.5, color: Ptg.muted, weight: 700),
                ),
              if (asStr(row['time_label']) != null &&
                  asStr(row['time_label']) != '—')
                Text(
                  asStr(row['time_label'])!,
                  style: PtgText.body(11.5, color: Ptg.muted, weight: 700),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- winners

class WinnersScreen extends ConsumerStatefulWidget {
  const WinnersScreen({super.key, required this.contestUuid});
  final String contestUuid;

  @override
  ConsumerState<WinnersScreen> createState() => _WinnersState();
}

class _WinnersState extends ConsumerState<WinnersScreen> {
  late Future<List<Board>> _f = ref
      .read(resultsRepoProvider)
      .winners(widget.contestUuid);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      title: Text('Winners', style: PtgText.display(22, weight: 700)),
    ),
    body: FutureBuilder<List<Board>>(
      future: _f,
      builder: (context, s) {
        if (s.hasError) {
          return StateMessage.error(
            _asApi(s.error!),
            onRetry: () => setState(() {
              _f = ref.read(resultsRepoProvider).winners(widget.contestUuid);
            }),
          );
        }
        if (!s.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Ptg.teal),
          );
        }
        final boards = s.data!;
        if (boards.isEmpty) {
          return const StateMessage(
            title: 'No winners yet',
            body: 'Winners will appear here once announced.',
            mood: PipMood.shy,
          );
        }
        return _BoardList(boards: boards);
      },
    ),
  );
}
