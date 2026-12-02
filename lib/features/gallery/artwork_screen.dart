import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/field.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../explore/kit.dart';
import '../explore/poster.dart';
import 'art_data.dart';

final artworkProvider = FutureProvider.autoDispose.family<Artwork, String>(
  (ref, uuid) async => Artwork.fromJson(
    (await ref.watch(apiProvider).get('/gallery/$uuid')).data,
  ),
  retry: (_, _) => null,
);

/// Opens the phone's share sheet. Replaceable in tests.
final shareLinkProvider = Provider<Future<void> Function(String)>(
  (ref) =>
      (url) => SharePlus.instance.share(ShareParams(uri: Uri.parse(url))),
);

/// One exhibited piece: like, share and "Apply to buy", as on the website.
class ArtworkScreen extends ConsumerStatefulWidget {
  const ArtworkScreen({super.key, required this.uuid});
  final String uuid;

  @override
  ConsumerState<ArtworkScreen> createState() => _ArtworkState();
}

class _ArtworkState extends ConsumerState<ArtworkScreen> {
  // Set after a tap; until then the loaded values show.
  bool? _liked;
  int? _likes;
  int? _shares;
  bool _busy = false;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  String? _formError;
  String? _sent;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).user;
    _name.text = user?.name ?? '';
    _email.text = user?.email ?? '';
    _phone.text = user?.phone ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m, {bool error = false}) =>
      showToast(context, m, error: error);

  Future<void> _like() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await ref
          .read(apiProvider)
          .post('/gallery/${widget.uuid}/like');
      if (!mounted) return;
      Haptics.tap();
      setState(() {
        _liked = asBool(r.data['liked']);
        _likes = asInt(r.data['like_count']);
      });
    } on ApiException catch (e) {
      _toast(e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(String url) async {
    // The website counts the tap, then opens the share sheet.
    unawaited(
      ref.read(apiProvider).post('/gallery/${widget.uuid}/share').then((r) {
        if (mounted) {
          setState(() => _shares = asInt(r.data['shares_count']));
        }
      }, onError: (_) {}),
    );
    await ref.read(shareLinkProvider)(url);
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (_name.text.trim().isEmpty || !_email.text.contains('@')) {
      setState(() => _formError = 'Enter your name and email.');
      return;
    }
    setState(() {
      _sending = true;
      _formError = null;
    });
    try {
      final r = await ref
          .read(apiProvider)
          .post(
            '/gallery/${widget.uuid}/inquire',
            body: {
              'name': _name.text.trim(),
              'email': _email.text.trim(),
              'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
              'message': _message.text.trim().isEmpty
                  ? null
                  : _message.text.trim(),
            },
          );
      if (mounted) setState(() => _sent = r.message);
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _formError =
              e.firstError('message') ?? e.firstError('email') ?? e.friendly,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(artworkProvider(widget.uuid));
    final d = async.value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Ptg.room,
        body: d != null
            ? _body(d)
            : SafeArea(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: async.hasError
                          ? StateMessage.error(
                              async.error is ApiException
                                  ? async.error! as ApiException
                                  : ApiException(
                                      kind: ApiErrorKind.unknown,
                                      message: 'Could not load this artwork.',
                                    ),
                              onRetry: () =>
                                  ref.invalidate(artworkProvider(widget.uuid)),
                            )
                          : const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                    ),
                    const Positioned(top: 0, left: 0, child: RoundBack()),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _body(Artwork d) {
    final soft = PtgText.body(14, color: Colors.white70, weight: 700);
    final liked = _liked ?? d.liked;
    final auction = d.auction;
    final image = d.imageUrl;
    final title = d.title;
    final badge = d.badge;
    final shareUrl = d.shareUrl;
    final canLike = d.canLike;
    Widget fact(String label, String? value) => value == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 88, child: Text(label, style: soft)),
                Expanded(
                  child: Text(
                    value,
                    style: PtgText.body(14.5, weight: 800, color: Colors.white),
                  ),
                ),
              ],
            ),
          );
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Stack(
          children: [
            GestureDetector(
              onTap: image == null
                  ? null
                  : () => Navigator.of(context).push(
                      FadeUpRoute(
                        builder: (_) => _FullPicture(url: image, title: title),
                      ),
                    ),
              child: Hero(
                tag: 'art-${widget.uuid}',
                child: Container(
                  color: Colors.black,
                  padding: EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top + 8,
                    bottom: 8,
                  ),
                  child: Poster(
                    title: title,
                    url: image,
                    width: double.infinity,
                    height: MediaQuery.sizeOf(context).height * .52,
                    radius: 0,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top,
              left: 0,
              child: const RoundBack(),
            ),
            if (image != null)
              Positioned(
                right: 10,
                bottom: 14,
                child: Pill(
                  'Tap to zoom',
                  color: Colors.white,
                  fill: Colors.black54,
                  icon: Icons.zoom_in_rounded,
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [d.typeLabel, badge].whereType<String>().join(' · '),
                style: PtgText.body(
                  13,
                  weight: 900,
                  color: d.isWinner ? Ptg.orangeLight : Ptg.tealLight,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: PtgText.display(28, weight: 700, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text('By ${d.artist}', style: soft),
              const SizedBox(height: 8),
              Text(
                '${d.views} views · '
                '${_likes ?? d.likes} likes · '
                '${_shares ?? d.shares} shares',
                style: PtgText.body(13.5, weight: 800, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (canLike) ...[
                    Expanded(
                      child: ChunkyButton(
                        label: liked ? 'Liked' : 'Like',
                        icon: liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        height: 50,
                        loading: _busy,
                        onPressed: _like,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ChunkyButton.secondary(
                      label: 'Share',
                      icon: Icons.share_rounded,
                      height: 50,
                      onPressed: () => _share(shareUrl),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'About this piece',
                style: PtgText.display(20, weight: 700, color: Colors.white),
              ),
              const SizedBox(height: 12),
              fact('Artist', d.artist),
              fact('Campus', d.campus),
              fact('Contest', d.contest ?? d.title),
              fact('Reference', d.reference),
              if (auction != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Apply to buy',
                        style: PtgText.display(20, weight: 700),
                      ),
                      if (auction.endsAt != null)
                        Text(
                          'Apply before ${auction.endsAt}',
                          style: PtgText.body(
                            13.5,
                            color: Ptg.muted,
                            weight: 700,
                          ),
                        ),
                      if (auction.note != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(auction.note!, style: PtgText.body(14)),
                        ),
                      const SizedBox(height: 12),
                      if (_sent != null)
                        Text(
                          _sent!,
                          style: PtgText.body(15, color: Ptg.tealDark),
                        )
                      else ...[
                        _field('Your name', _name),
                        _field(
                          'Email',
                          _email,
                          type: TextInputType.emailAddress,
                        ),
                        _field(
                          'Phone (optional)',
                          _phone,
                          type: TextInputType.phone,
                        ),
                        _field('Message (optional)', _message, lines: 3),
                        if (_formError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _formError!,
                              style: PtgText.body(
                                14,
                                color: Ptg.danger,
                                weight: 800,
                              ),
                            ),
                          ),
                        ChunkyButton(
                          label: 'Send inquiry',
                          height: 50,
                          loading: _sending,
                          onPressed: _send,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController c, {
    TextInputType? type,
    int lines = 1,
  }) => PtgField(label: label, controller: c, keyboard: type, lines: lines);
}

/// The picture on its own, black all round, to pinch and drag.
class _FullPicture extends StatelessWidget {
  const _FullPicture({required this.url, required this.title});
  final String url;
  final String title;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: Semantics(
                  label: title,
                  child: NetImage(url, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top,
            left: 0,
            child: const RoundBack(),
          ),
        ],
      ),
    ),
  );
}
