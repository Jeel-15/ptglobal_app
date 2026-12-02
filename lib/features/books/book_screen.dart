import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../explore/kit.dart';
import '../explore/poster.dart';
import 'book_data.dart';
import 'books_screen.dart';
import 'reader_screen.dart';

final bookProvider = FutureProvider.autoDispose.family<BookDetail, String>(
  (ref, slug) async => BookDetail.fromJson(
    (await ref.watch(apiProvider).get('/books/$slug')).data,
  ),
  retry: (_, _) => null,
);

/// One book: details, "Read now" or "Pay & read", more in the category.
class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<BookScreen> createState() => _BookState();
}

class _BookState extends ConsumerState<BookScreen> {
  bool _busy = false;
  String? _note;

  /// The website cannot confirm a live book payment either: it only creates the
  /// order. So the gateway sheet is never opened here, and no money is taken
  /// that the server could not turn into a purchase.
  Future<void> _buy(BookDetail d) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final r = await ref
          .read(apiProvider)
          .post(
            '/books/${widget.slug}/pay',
            body: {'gateway': d.defaultGateway ?? 'razorpay'},
          );
      if (!mounted) return;
      if (asBool(r.data['paid'])) {
        Haptics.success();
        _note = r.message;
        ref.invalidate(bookProvider(widget.slug));
      } else {
        _note =
            'Online payment for this book is not available yet. You have not been charged.';
      }
    } on ApiException catch (e) {
      _note = e.firstError('payment') ?? e.firstError('gateway') ?? e.friendly;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bookProvider(widget.slug));
    final d = async.value;
    if (d != null) return _body(d);
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: AsyncView<BookDetail>(
        value: async,
        data: _body,
        errorText: 'Could not load this book.',
        onRetry: () => ref.invalidate(bookProvider(widget.slug)),
      ),
    );
  }

  /// The one big button at the bottom, with the price beside it.
  Widget _bar(BookDetail d) {
    final canRead = d.canRead;
    final paid = d.card.isPaid;
    final note = PtgText.body(13.5, color: Ptg.muted, weight: 700);
    final Widget action;
    if (canRead) {
      action = ChunkyButton(
        label: paid ? 'Continue reading' : 'Read now',
        icon: Icons.menu_book_rounded,
        height: 52,
        onPressed: () => Navigator.of(context).push(
          FadeUpRoute(
            builder: (_) => ReaderScreen(
              slug: widget.slug,
              title: d.title.isEmpty ? 'Book' : d.title,
            ),
          ),
        ),
      );
    } else if (!d.hasFile) {
      action = Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'This book is not ready to read yet.',
          textAlign: TextAlign.center,
          style: note,
        ),
      );
    } else if (paid) {
      action = ChunkyButton(
        label: 'Pay ${d.totalLabel} & read',
        height: 52,
        loading: _busy,
        onPressed: () => _buy(d),
      );
    } else {
      action = const SizedBox.shrink();
    }
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_note != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _note!,
                    textAlign: TextAlign.center,
                    style: PtgText.body(14, weight: 800),
                  ),
                ),
              action,
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BookDetail d) {
    final title = d.title;
    final note = PtgText.body(14, color: Ptg.muted, weight: 700);
    final paid = d.card.isPaid;
    final cover = d.card.cover;
    final (ground, _, _) = Poster.colorsFor(title);
    final by = d.byLine;
    final related = d.related;
    final category = d.card.category;
    return HeroScaffold(
      heroHeight: 340,
      bar: ground,
      bottom: _bar(d),
      hero: Stack(
        fit: StackFit.expand,
        children: [
          // The cover, blown up and softened, as the room behind itself.
          if (cover != null)
            NetImage(cover, fit: BoxFit.cover)
          else
            ColoredBox(color: ground),
          ColoredBox(color: ground.withValues(alpha: cover == null ? 0 : .78)),
          Align(
            alignment: const Alignment(0, -.1),
            child: Container(
              width: 150,
              height: 225,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Poster(
                title: title,
                url: cover,
                radius: 12,
                book: true,
                printTitle: true,
              ),
            ),
          ),
        ],
      ),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (category != null) Pill(category, icon: Icons.sell_rounded),
            Pill(
              d.card.feeLabel,
              color: paid ? Ptg.orangeDark : Ptg.tealDark,
              fill: paid ? Ptg.tintOrange : Ptg.tintTeal,
            ),
            const Pill('Read in app', icon: Icons.lock_rounded),
          ],
        ),
        const SizedBox(height: 10),
        Text(title, style: PtgText.display(28, weight: 700)),
        if (by.isNotEmpty) Text(by, style: note),
        if (d.excerpt != null) ...[
          const SizedBox(height: 14),
          Text(
            d.excerpt!,
            style: PtgText.display(17, weight: 600, color: Ptg.tealDark),
          ),
        ],
        if (d.description != null) ...[
          const SectionTitle('About this book'),
          ReadMore(d.description!, lines: 6),
        ],
        const SizedBox(height: 12),
        Text('Read inside the app only — no file download.', style: note),
        if (related.isNotEmpty) ...[
          const SectionTitle('More in this category'),
          SizedBox(
            height:
                (130 * 1.5) + 80 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: related.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => BookTile(book: related[i], width: 130),
            ),
          ),
        ],
      ],
    );
  }
}
