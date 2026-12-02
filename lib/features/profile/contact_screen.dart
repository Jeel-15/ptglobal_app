import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/field.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';

/// The website's contact form; messages land in the same admin inbox.
class ContactScreen extends ConsumerStatefulWidget {
  const ContactScreen({super.key});

  @override
  ConsumerState<ContactScreen> createState() => _ContactState();
}

class _ContactState extends ConsumerState<ContactScreen> {
  late final _user = ref.read(sessionProvider).user;
  late final _first = TextEditingController(text: _user?.firstName ?? '');
  late final _last = TextEditingController(
    text: (_user?.name.trim().split(RegExp(r'\s+')).skip(1).join(' ')) ?? '',
  );
  late final _email = TextEditingController(text: _user?.email ?? '');
  late final _phone = TextEditingController(text: _user?.phone ?? '');
  final _message = TextEditingController();
  String? _subject = 'support';
  bool _busy = false, _sent = false;
  String? _err;

  /// Used when the server does not send the list.
  static const _fallback = [('support', 'Support')];

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _phone, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if ([
      _first,
      _last,
      _email,
      _phone,
      _message,
    ].any((c) => c.text.trim().isEmpty)) {
      setState(() => _err = 'Please fill every field.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await ref
          .read(apiProvider)
          .post(
            '/contact',
            body: {
              'first_name': _first.text.trim(),
              'last_name': _last.text.trim(),
              'email': _email.text.trim(),
              'phone': _phone.text.trim(),
              'subject': _subject,
              'message': _message.text.trim(),
            },
          );
      if (!mounted) return;
      Haptics.success();
      setState(() {
        _busy = false;
        _sent = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = e.errors.values.firstOrNull?.firstOrNull ?? e.friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).value ?? const {};
    final listed = [
      for (final s in asMapList(asMap(config['support'])['contact_subjects']))
        if (asStr(s['key']) != null)
          (asStr(s['key'])!, asStr(s['label']) ?? asStr(s['key'])!),
    ];
    final subjects = listed.isEmpty ? _fallback : listed;
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Contact support', style: PtgText.display(21, weight: 700)),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, color: Ptg.navy),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: _sent
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Thanks! Your message was sent. We will get back to you soon.',
                  textAlign: TextAlign.center,
                  style: PtgText.body(16, weight: 800),
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _input('First name', _first),
                  _input('Last name', _last),
                  _input('Email', _email, type: TextInputType.emailAddress),
                  _input(
                    'Phone',
                    _phone,
                    type: TextInputType.phone,
                    formatters: [LengthLimitingTextInputFormatter(30)],
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (key, label) in subjects)
                        ChoiceChip(
                          label: Text(label),
                          selected: _subject == key,
                          onSelected: (_) => setState(() => _subject = key),
                          selectedColor: Ptg.tintTeal,
                          labelStyle: PtgText.body(13.5, weight: 800),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _input('Message', _message, lines: 5),
                  if (_err != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _err!,
                        style: PtgText.body(14, color: Ptg.danger, weight: 800),
                      ),
                    ),
                  ChunkyButton(
                    label: 'Send message',
                    loading: _busy,
                    onPressed: _send,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _input(
    String label,
    TextEditingController c, {
    TextInputType? type,
    List<TextInputFormatter>? formatters,
    int lines = 1,
  }) => PtgField(
    label: label,
    controller: c,
    keyboard: type,
    formatters: formatters,
    lines: lines,
    capitalization: lines > 1
        ? TextCapitalization.sentences
        : (type == null ? TextCapitalization.words : TextCapitalization.none),
  );
}
