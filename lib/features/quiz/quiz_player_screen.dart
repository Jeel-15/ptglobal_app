import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_exception.dart';
import '../../core/pip.dart';
import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import 'audio_passage.dart';
import 'question_media.dart';
import 'data/quiz_models.dart';
import 'data/quiz_repository.dart';
import '../results/results_screens.dart';

part 'quiz_answer_area.dart';

enum _Save { saved, saving, retrying }

/// Quiz player (S5). Server owns the clock and the answers:
///  * every change is autosaved (debounced for typing) and retried while
///    offline; the timer re-syncs from each save response;
///  * leaving keeps the attempt in progress (it resumes via /play);
///  * on submit, all pending saves are flushed first.
class QuizPlayerScreen extends ConsumerStatefulWidget {
  const QuizPlayerScreen({
    super.key,
    required this.contestUuid,
    required this.levelId,
    required this.levelName,
    this.repository,
    this.resultBuilder,
  });

  /// Assessments use this player too, with their own endpoints and result.
  final QuizRepository? repository;
  final Widget Function(String attemptUuid)? resultBuilder;
  final String contestUuid;
  final int levelId;
  final String levelName;

  @override
  ConsumerState<QuizPlayerScreen> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<QuizPlayerScreen> {
  QuizSession? _s;
  ApiException? _error;
  bool _loading = true;
  bool _submitting = false;
  int _i = 0;
  DateTime? _deadline;
  int _remaining = 0;
  Timer? _tick;
  _Save _save = _Save.saved;
  final _timers = <int, Timer>{};
  final _dirty = <int>{};
  // Bumped on every edit, so an answer typed while an older one is still being
  // sent is never mistaken for saved.
  final _version = <int, int>{};
  final _sending = <int, Future<void>>{};
  bool _expiredHandled = false;
  final _pip = PipController()..mood = PipMood.thinking;

  QuizRepository get _repo => widget.repository ?? ref.read(quizRepoProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tick?.cancel();
    for (final t in _timers.values) {
      t.cancel();
    }
    _pip.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.start(widget.contestUuid, widget.levelId);
      if (!mounted) return;
      if (r.submitted || r.session == null) {
        _toResult(attempt: r.attemptUuid, auto: true);
        return;
      }
      _begin(r.session!);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  void _begin(QuizSession s) {
    _s = s;
    // Orderings already chosen in this attempt (the server cannot tell us).
    final chosen = ref.read(prefsProvider).getStringList(_orderKey) ?? const [];
    for (final q in s.questions) {
      q.orderChosen = chosen.contains('${q.id}');
    }
    _syncClock(s.remainingSeconds);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    setState(() => _loading = false);
  }

  String get _orderKey => 'quiz.ordered.${_s!.attemptUuid}';

  void _rememberOrder(QuizQuestion q) {
    final prefs = ref.read(prefsProvider);
    final chosen = {...?prefs.getStringList(_orderKey), '${q.id}'};
    prefs.setStringList(_orderKey, chosen.toList());
  }

  void _syncClock(int seconds) {
    _deadline = DateTime.now().add(Duration(seconds: seconds));
    _remaining = seconds;
  }

  void _onTick() {
    if (_deadline == null || !mounted) return;
    final r = _deadline!.difference(DateTime.now()).inSeconds;
    setState(() => _remaining = r < 0 ? 0 : r);
    if (_remaining <= 0 && !_expiredHandled) {
      _expiredHandled = true;
      if (_s?.settings.autoSubmit ?? true) _submit(auto: true);
    }
  }

  // ----------------------------------------------------------- autosave

  void _changed(QuizQuestion q, {bool instant = false}) {
    if (q.mode == 'ordering') _rememberOrder(q);
    _dirty.add(q.id);
    _version[q.id] = (_version[q.id] ?? 0) + 1;
    _timers[q.id]?.cancel();
    setState(() => _save = _Save.saving);
    _timers[q.id] = Timer(
      instant
          ? const Duration(milliseconds: 120)
          : const Duration(milliseconds: 650),
      () => _flush(q),
    );
  }

  /// One request per question at a time; a running one re-sends the newest
  /// answer before it finishes.
  Future<void> _flush(QuizQuestion q) {
    final running = _sending[q.id];
    if (running != null) return running;
    final f = _send(q).whenComplete(() {
      _sending.remove(q.id);
    });
    return _sending[q.id] = f;
  }

  Future<void> _send(QuizQuestion q) async {
    while (_dirty.contains(q.id)) {
      final version = _version[q.id];
      try {
        final r = await _repo.answer(widget.contestUuid, _s!.attemptUuid, q);
        if (_version[q.id] == version) _dirty.remove(q.id);
        if (r.remaining != null) _syncClock(r.remaining!);
        if (r.submitted) {
          _toResult();
          return;
        }
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.conflict) {
          _toResult();
          return;
        }
        if (e.isOffline ||
            e.kind == ApiErrorKind.server ||
            e.kind == ApiErrorKind.throttled) {
          if (mounted) {
            setState(() => _save = _Save.retrying);
            _timers[q.id]?.cancel();
            _timers[q.id] = Timer(const Duration(seconds: 3), () => _flush(q));
          }
        } else {
          _dirty.remove(q.id);
          if (mounted) _toast(e.friendly);
        }
        return;
      }
    }
    if (mounted && _dirty.isEmpty) setState(() => _save = _Save.saved);
  }

  /// Sends everything still unsaved. False when some answer could not be sent.
  Future<bool> _flushAll() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      for (final t in _timers.values) {
        t.cancel();
      }
      for (final q
          in _s!.questions.where((q) => _dirty.contains(q.id)).toList()) {
        await _flush(q);
      }
      if (_dirty.isEmpty) return true;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    return _dirty.isEmpty;
  }

  // ------------------------------------------------------------- submit

  Future<void> _submit({bool auto = false}) async {
    if (_submitting || _s == null) return;
    if (!auto) {
      final left = _s!.questions.where((q) => !q.answered).length;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Submit ${widget.levelName}?',
            style: PtgText.display(22),
          ),
          content: Text(
            left == 0
                ? 'All questions are answered. You cannot change answers after submitting.'
                : '$left question${left == 1 ? '' : 's'} unanswered. You cannot change answers after submitting.',
            style: PtgText.body(15, color: Ptg.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Keep going', style: PtgText.body(15, weight: 800)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                'Submit',
                style: PtgText.body(15, weight: 800, color: Ptg.tealDark),
              ),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _submitting = true);
    try {
      final saved = await _flushAll();
      // Submitting now would lose the unsaved answers for good. When the time
      // is up there is nothing to wait for: the server closes the attempt.
      if (!saved && !auto) {
        if (!mounted) return;
        setState(() => _submitting = false);
        for (final q in _s!.questions.where((q) => _dirty.contains(q.id))) {
          unawaited(_flush(q));
        }
        _toast(
          'Some answers are not saved yet. Check your internet, wait for '
          '"Saved", then submit again.',
        );
        return;
      }
      await _repo.submit(widget.contestUuid, _s!.attemptUuid);
      _tick?.cancel();
      _toResult();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.kind == ApiErrorKind.conflict) {
        _toResult();
        return;
      }
      setState(() => _submitting = false);
      _toast(e.friendly);
    }
  }

  void _toResult({String? attempt, bool auto = false}) {
    if (!mounted) return;
    _tick?.cancel();
    final uuid = attempt ?? _s?.attemptUuid;
    if (uuid == null) {
      Navigator.of(context).pop();
      return;
    }
    final other = widget.resultBuilder;
    if (other != null) {
      Navigator.of(
        context,
      ).pushReplacement(FadeUpRoute(builder: (_) => other(uuid)));
      return;
    }
    Navigator.of(context).pushReplacement(
      FadeUpRoute(
        builder: (_) => ResultScreen(
          contestUuid: widget.contestUuid,
          attemptUuid: uuid,
          levelName: widget.levelName,
          justSubmitted: true,
          autoSubmitted: auto,
        ),
      ),
    );
  }

  void _toast(String m) => showToast(context, m);

  Future<bool> _confirmLeave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Leave the quiz?', style: PtgText.display(22)),
        content: Text(
          'Your answers are saved, but the timer keeps running even if you leave. If it runs out, the attempt is submitted automatically. You can resume from the contest page until then.',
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
              'Leave',
              style: PtgText.body(15, weight: 800, color: Ptg.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    if (await _flushAll() || !mounted) return true;
    final lose = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Not saved yet', style: PtgText.display(22)),
        content: Text(
          'Some answers have not reached the server (no internet?). If you leave now they will be lost.',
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
              'Leave anyway',
              style: PtgText.body(15, weight: 800, color: Ptg.danger),
            ),
          ),
        ],
      ),
    );
    return lose == true;
  }

  // ---------------------------------------------------------------- UI

  String get _clock {
    final m = _remaining ~/ 60, s = _remaining % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Ptg.cream,
        body: Center(child: CircularProgressIndicator(color: Ptg.teal)),
      );
    }
    if (_error != null || _s == null) {
      return Scaffold(
        backgroundColor: Ptg.cream,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: StateMessage.error(
          _error ??
              ApiException(
                kind: ApiErrorKind.unknown,
                message: 'Could not start',
              ),
          onRetry: _load,
        ),
      );
    }
    final s = _s!;
    if (s.questions.isEmpty) {
      return Scaffold(
        backgroundColor: Ptg.cream,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: const StateMessage(
          title: 'No questions yet',
          body: 'This level has no questions assigned. Please try again later.',
          mood: PipMood.shy,
        ),
      );
    }
    final q = s.questions[_i];
    final last = _i == s.questions.length - 1;
    final passage = s.passageFor(q);
    final urgent = _remaining <= 60;
    final canNext = !(s.settings.mustAnswer && !q.answered);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave() && mounted) nav.pop();
      },
      child: Scaffold(
        backgroundColor: Ptg.cream,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded, color: Ptg.navy),
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        if (await _confirmLeave() && mounted) {
                          nav.pop();
                        }
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.levelName,
                            style: PtgText.display(17, weight: 700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Row(
                            children: [
                              Icon(
                                _save == _Save.saved
                                    ? Icons.cloud_done_rounded
                                    : _save == _Save.saving
                                    ? Icons.cloud_upload_rounded
                                    : Icons.cloud_off_rounded,
                                size: 14,
                                color: _save == _Save.retrying
                                    ? Ptg.orangeDark
                                    : Ptg.muted,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  switch (_save) {
                                    _Save.saved => 'Saved',
                                    _Save.saving => 'Saving…',
                                    _Save.retrying => 'Offline · retrying',
                                  },
                                  style: PtgText.body(
                                    11.5,
                                    weight: 800,
                                    color: _save == _Save.retrying
                                        ? Ptg.orangeDark
                                        : Ptg.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (s.settings.showTimer)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: urgent ? Ptg.dangerTint : Ptg.tintTeal,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.timer_rounded,
                              size: 16,
                              color: urgent ? Ptg.danger : Ptg.tealDark,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _clock,
                              style:
                                  PtgText.body(
                                    15,
                                    weight: 850,
                                    color: urgent ? Ptg.danger : Ptg.tealDark,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: SegmentedProgress(
                        count: s.questions.length.clamp(1, 30),
                        value: quizProgressValue(_i, q.answered),
                        animate: true,
                        height: 8,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_i + 1}/${s.questions.length}',
                      style: PtgText.body(13, weight: 850),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Ptg.base,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(.04, 0),
                        end: Offset.zero,
                      ).animate(a),
                      child: c,
                    ),
                  ),
                  child: ListView(
                    key: ValueKey(q.id),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      if (s.settings.showCategory && q.category != null ||
                          s.settings.showMarks)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Wrap(
                            spacing: 8,
                            children: [
                              if (s.settings.showCategory && q.category != null)
                                _Pill(q.category!),
                              if (s.settings.showMarks)
                                _Pill(
                                  '${q.marks % 1 == 0 ? q.marks.toInt() : q.marks} mark${q.marks == 1 ? '' : 's'}',
                                ),
                            ],
                          ),
                        ),
                      if (passage != null && passage.isAudio)
                        AudioPassageCard(
                          key: ValueKey(passage.id),
                          passage: passage,
                          contestUuid: widget.contestUuid,
                          attemptUuid: s.attemptUuid,
                        ),
                      if (passage?.body != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Ptg.tintOrange,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: HtmlLite(passage!.body!),
                        ),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Ptg.line, width: 1.5),
                        ),
                        child: HtmlLite(q.statement),
                      ),
                      const SizedBox(height: 16),
                      _AnswerArea(
                        q: q,
                        onChanged: (instant) {
                          setState(() {});
                          _changed(q, instant: instant);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Ptg.line, width: 1.5)),
                ),
                child: Row(
                  children: [
                    if (s.settings.showBack && _i > 0) ...[
                      SizedBox(
                        width: 60,
                        child: ChunkyButton.secondary(
                          label: '',
                          icon: Icons.arrow_back_rounded,
                          height: 52,
                          onPressed: () => setState(() => _i--),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    if (s.settings.showPalette)
                      SizedBox(
                        width: 60,
                        child: ChunkyButton.secondary(
                          label: '',
                          icon: Icons.grid_view_rounded,
                          height: 52,
                          onPressed: () => _palette(s),
                        ),
                      ),
                    if (s.settings.showPalette) const SizedBox(width: 10),
                    Expanded(
                      child: ChunkyButton(
                        label: last
                            ? 'Review & submit'
                            : (q.answered || !s.settings.allowSkip
                                  ? 'Next'
                                  : 'Skip'),
                        height: 52,
                        loading: _submitting,
                        color: last ? Ptg.teal : Ptg.orange,
                        shadowColor: last ? Ptg.tealDark : Ptg.orangeDark,
                        textColor: last ? Colors.white : Ptg.navy,
                        onPressed: canNext
                            ? () {
                                if (last) {
                                  _submit();
                                } else {
                                  Haptics.tap();
                                  setState(() => _i++);
                                }
                              }
                            : null,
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

  void _palette(QuizSession s) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Questions', style: PtgText.display(21, weight: 700)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var n = 0; n < s.questions.length; n++)
                    Pressable(
                      onTap: () {
                        Navigator.pop(c);
                        setState(() => _i = n);
                      },
                      child: Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: n == _i
                              ? Ptg.navy
                              : s.questions[n].answered
                              ? Ptg.tintTeal
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: s.questions[n].answered
                                ? Ptg.teal
                                : Ptg.line,
                            width: 1.6,
                          ),
                        ),
                        child: Text(
                          '${n + 1}',
                          style: PtgText.body(
                            15,
                            weight: 850,
                            color: n == _i ? Colors.white : Ptg.navy,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${s.questions.where((q) => q.answered).length} of ${s.questions.length} answered',
                style: PtgText.body(13.5, color: Ptg.muted, weight: 700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
