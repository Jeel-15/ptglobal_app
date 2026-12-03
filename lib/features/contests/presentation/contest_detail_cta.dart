part of 'contest_detail_screen.dart';

class _Cta extends ConsumerStatefulWidget {
  const _Cta({required this.detail});
  final ContestDetail detail;

  @override
  ConsumerState<_Cta> createState() => _CtaState();
}

class _CtaState extends ConsumerState<_Cta> {
  bool _busy = false;
  bool _adding = false;

  Future<void> _play(JourneyLevel l) async {
    final uuid = widget.detail.summary.uuid;
    if (uuid == null) return;
    ContestLevel? lv;
    for (final x in widget.detail.levels) {
      if (x.id == l.levelId) lv = x;
    }
    final go = await confirmStart(
      context,
      contestName: widget.detail.summary.name,
      level: lv,
      levelName: l.name,
      resuming: l.status.toLowerCase().contains('progress'),
    );
    if (!go || !mounted) return;
    Haptics.tap();
    await Navigator.of(context).push(
      FadeUpRoute(
        builder: (_) => QuizPlayerScreen(
          contestUuid: uuid,
          levelId: l.levelId,
          levelName: l.name,
        ),
      ),
    );
    if (!mounted) return;
    ref.invalidate(contestDetailProvider(uuid));
    unawaited(ref.read(dashboardProvider.notifier).refresh());
  }

  Future<void> _go(bool alreadyRegistered) async {
    if (_busy) return;
    Haptics.tap();
    setState(() => _busy = true);
    await startRegistration(
      context,
      ref,
      widget.detail,
      alreadyRegistered: alreadyRegistered,
    );
    if (mounted) setState(() => _busy = false);
  }

  /// The website's "Add to cart", beside Register.
  Future<void> _openCart() async {
    await Navigator.of(
      context,
    ).push(FadeUpRoute(builder: (_) => const CartScreen()));
    if (mounted) ref.invalidate(cartInfoProvider);
  }

  Future<void> _addToCart() async {
    final uuid = widget.detail.summary.uuid;
    if (uuid == null || _adding) return;
    setState(() => _adding = true);
    Haptics.tap();
    String message;
    var added = false;
    try {
      final r = await ref
          .read(apiProvider)
          .post('/cart/items', body: {'contest': uuid});
      message = r.message;
      added = true;
    } on ApiException catch (e) {
      message = e.firstError('contest') ?? e.friendly;
    }
    if (!mounted) return;
    ref.invalidate(cartInfoProvider);
    setState(() => _adding = false);
    Haptics.tap();
    showToast(
      context,
      message,
      actionLabel: added ? 'View cart' : null,
      onAction: _openCart,
    );
  }

  /// "Add to cart" until it is in the cart; then a calm "In your cart" that
  /// opens the cart. It never looks like something still to do.
  Widget _cartButton({required bool inCart}) => inCart
      ? TextButton.icon(
          onPressed: _openCart,
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text('In your cart · View cart'),
          style: TextButton.styleFrom(foregroundColor: Ptg.tealDark),
        )
      : TextButton.icon(
          onPressed: _adding ? null : _addToCart,
          icon: _adding
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Icon(Icons.add_shopping_cart_rounded, size: 18),
          label: Text(_adding ? 'Adding…' : 'Add to cart'),
          style: TextButton.styleFrom(foregroundColor: Ptg.tealDark),
        );

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isStudentProvider)) {
      return const BottomNote(
        'Contests are for students. You can read everything about it here.',
      );
    }
    final d = widget.detail;
    final registered = d.summary.registered;
    final unpaid =
        registered &&
        !d.confirmed &&
        const {
          'pending',
          'unpaid',
          'failed',
          'created',
        }.contains(d.paymentStatus);
    final fee = d.feeTotalLabel;
    final journeys = ref.watch(dashboardProvider).data?.journeys ?? const [];
    Journey? journey;
    for (final j in journeys) {
      if (j.slug == d.summary.slug) journey = j;
    }
    JourneyLevel? level;
    for (final l in journey?.levels ?? const <JourneyLevel>[]) {
      if (l.current) level = l;
    }
    String label;
    VoidCallback? action;
    var icon = false;
    if (unpaid) {
      label = 'Complete payment${fee != null ? ' · $fee' : ''}';
      action = () => _go(true);
    } else if (registered && d.confirmed && level != null) {
      ContestLevel? cl;
      for (final x in d.levels) {
        if (x.id == level.levelId) cl = x;
      }
      final retake =
          cl != null && cl.attemptsUsed > 0 && cl.maxAttempts != null;
      label = level.status.toLowerCase().contains('progress')
          ? 'Resume ${level.name}'
          : retake
          ? 'Retake ${level.name} · attempt ${cl.attemptsUsed + 1} of ${cl.maxAttempts}'
          : 'Start ${level.name}';
      action = () => _play(level!);
    } else if (registered) {
      final spent =
          d.levels.isNotEmpty &&
          d.levels.every(
            (x) =>
                x.state == 'is-failed' &&
                x.maxAttempts != null &&
                x.attemptsUsed >= x.maxAttempts!,
          );
      label = spent
          ? 'All attempts used'
          : d.isUpload
          ? 'You are registered'
          : (journey?.progressLabel ?? 'You are registered');
      icon = true;
    } else if (d.canRegister) {
      label =
          '${d.summary.actionLabel ?? 'Register'}${fee != null && !d.summary.isFree ? ' · $fee' : ''}';
      action = () => _go(false);
    } else {
      label = d.blockReason ?? d.summary.statusLabel ?? 'Not available';
    }
    return Container(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        14 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Ptg.line, width: 1.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChunkyButton(
            label: label,
            icon: icon ? Icons.check_circle_rounded : null,
            loading: _busy,
            color: action != null ? Ptg.orange : Ptg.lineDark,
            shadowColor: action != null ? Ptg.orangeDark : Ptg.muted,
            onPressed: action,
          ),
          if (!registered && d.canRegister)
            _cartButton(
              inCart: ref.watch(
                cartInfoProvider.select(
                  (c) => c.value?.has(d.summary.uuid) ?? false,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void _openSide(BuildContext context, SideContest c) {
  Navigator.of(context).push(
    FadeUpRoute(
      builder: (_) => ContestDetailScreen(
        summary: ContestSummary(
          id: 0,
          uuid: c.uuid,
          slug: c.slug,
          name: c.name,
          imageUrl: c.imageUrl,
        ),
      ),
    ),
  );
}
