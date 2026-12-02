part of 'contest_detail_screen.dart';

class _Partner extends StatelessWidget {
  const _Partner(this.p);
  final Partner p;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 92,
    child: Column(
      children: [
        Container(
          width: 72,
          height: 72,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Ptg.line, width: 1.5),
          ),
          child: NetImage(
            p.logoUrl,
            fit: BoxFit.contain,
            fallback: Center(
              child: Text(
                p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                style: PtgText.display(24, color: Ptg.tealDark),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          p.name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: PtgText.body(11.5, weight: 800),
        ),
        if (p.roleLabel.isNotEmpty)
          Text(
            p.roleLabel,
            textAlign: TextAlign.center,
            style: PtgText.body(10.5, color: Ptg.muted, weight: 700),
          ),
      ],
    ),
  );
}

class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.id, this.poster});
  final String id;
  final String? poster;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => showPromoVideo(context, id),
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetImage(
              poster ?? 'https://img.youtube.com/vi/$id/hqdefault.jpg',
              fit: BoxFit.cover,
            ),
            Container(color: Colors.black.withValues(alpha: .25)),
            Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: Ptg.orange,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 36,
                  color: Ptg.navy,
                ),
              ),
            ),
            Positioned(
              left: 14,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Watch the contest video',
                  style: PtgText.body(12, weight: 800, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Full-screen YouTube player (embedded iframe in a WebView).
void showPromoVideo(BuildContext context, String id) {
  Haptics.tap();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _VideoPage(id: id),
    ),
  );
}

class _VideoPage extends StatefulWidget {
  const _VideoPage({required this.id});
  final String id;

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  late final WebViewController _c = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.black)
    ..loadHtmlString(
      '<html><body style="margin:0;background:#000"><iframe width="100%" height="100%" '
      'style="position:absolute;inset:0;border:0" '
      'src="https://www.youtube.com/embed/${widget.id}?autoplay=1&playsinline=1&rel=0" '
      'allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen></iframe></body></html>',
      baseUrl: 'https://www.ptglobaledu.com',
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      systemOverlayStyle: SystemUiOverlayStyle.light,
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(
        'Contest video',
        style: PtgText.display(18, color: Colors.white),
      ),
    ),
    body: SafeArea(child: WebViewWidget(controller: _c)),
  );
}

class _Downloads extends ConsumerStatefulWidget {
  const _Downloads({required this.detail});
  final ContestDetail detail;

  @override
  ConsumerState<_Downloads> createState() => _DownloadsState();
}

class _DownloadsState extends ConsumerState<_Downloads> {
  String? _busy;

  Future<void> _open(String key, String path, String name) async {
    if (_busy != null) return;
    setState(() => _busy = key);
    final err = await openApiFile(ref, path, name);
    if (!mounted) return;
    setState(() => _busy = null);
    if (err != null) showToast(context, err);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    final uuid = d.summary.uuid;
    if (uuid == null) return const SizedBox.shrink();
    final items = <(String, String, String, String, bool)>[
      if (d.hasBrochure)
        (
          'brochure',
          'Brochure (PDF)',
          '/contests/$uuid/brochure',
          'brochure-${d.summary.slug}.pdf',
          false,
        ),
      if (d.hasEssayForm)
        (
          'essay',
          'Essay form',
          '/contests/$uuid/essay-form',
          'essay-form-${d.summary.slug}.pdf',
          false,
        ),
      for (final m in d.reading)
        (
          'r${m.id}',
          m.title,
          '/contests/$uuid/reading/${m.id}',
          'reading-${m.id}.pdf',
          m.locked,
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Section('Downloads'),
          for (final i in items)
            Pressable(
              onTap: i.$5 ? null : () => _open(i.$1, i.$3, i.$4),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: i.$5 ? Ptg.tintNavy : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Ptg.line, width: 1.5),
                ),
                child: Row(
                  children: [
                    Icon(
                      i.$5 ? Icons.lock_rounded : Icons.picture_as_pdf_rounded,
                      color: i.$5 ? Ptg.muted : Ptg.danger,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        i.$5 ? '${i.$2} · register to unlock' : i.$2,
                        style: PtgText.body(
                          15,
                          weight: 800,
                          color: i.$5 ? Ptg.muted : Ptg.navy,
                        ),
                      ),
                    ),
                    if (_busy == i.$1)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Ptg.teal,
                        ),
                      )
                    else if (!i.$5)
                      const Icon(Icons.download_rounded, color: Ptg.tealDark),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(t, style: PtgText.display(20, weight: 700)),
  );
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.dates, this.embedded = false});
  final List<KeyDate> dates;
  final bool embedded;

  @override
  Widget build(BuildContext context) => Container(
    padding: embedded
        ? EdgeInsets.zero
        : const EdgeInsets.fromLTRB(16, 14, 16, 4),
    decoration: embedded
        ? null
        : BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Ptg.line, width: 1.5),
          ),
    child: Column(
      children: [
        for (final d in dates)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: switch (d.state) {
                      'done' => Ptg.teal,
                      'next' => Ptg.orange,
                      _ => Ptg.tintNavy,
                    },
                  ),
                  child: d.state == 'done'
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.label,
                        style: PtgText.body(13, color: Ptg.muted, weight: 800),
                      ),
                      Text(d.value, style: PtgText.body(15, weight: 800)),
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
