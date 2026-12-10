import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'page_heroes_data.dart';

/// The website's Add / Edit page hero window: the page (fixed once made), the
/// small line above the title, the title and lead, up to four highlight points,
/// the banner picture, the search-engine text and whether it is published.
/// Choosing a page when adding fills the website's suggested copy.
class PageHeroFormScreen extends ConsumerWidget {
  const PageHeroFormScreen({super.key, this.hero, required this.can});
  final Map<String, dynamic>? hero;
  final PageHeroCan can;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pageHeroOptionsProvider);
    return async.when(
      data: (o) => _Form(hero: hero, can: can, options: o),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Page hero')),
        body: const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Page hero')),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(pageHeroOptionsProvider),
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.hero, required this.can, required this.options});
  final Map<String, dynamic>? hero;
  final PageHeroCan can;
  final PageHeroOptions options;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _h = widget.hero ?? const {};
  late final List<Map<String, dynamic>> _points = asMapList(_h['points']);

  late final Map<String, TextEditingController> _c = {
    'eyebrow': TextEditingController(text: asStr(_h['eyebrow']) ?? ''),
    'title': TextEditingController(text: asStr(_h['title']) ?? ''),
    'description': TextEditingController(text: asStr(_h['description']) ?? ''),
    'meta_title': TextEditingController(text: asStr(_h['meta_title']) ?? ''),
    'meta_description': TextEditingController(
      text: asStr(_h['meta_description']) ?? '',
    ),
    for (var i = 0; i < 4; i++) ...{
      'icon$i': TextEditingController(text: _point(i, 'icon')),
      'ptitle$i': TextEditingController(text: _point(i, 'title')),
      'ptext$i': TextEditingController(text: _point(i, 'text')),
    },
  };
  late String _pageKey = asStr(_h['page_key']) ?? '';
  late bool _published = widget.hero == null ? true : asBool(_h['published']);
  String? _picked;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.hero != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_h['id']);

  String _point(int i, String key) =>
      i < _points.length ? (asStr(_points[i][key]) ?? '') : '';

  /// The pages with no hero yet (the website lists only these when adding).
  List<Map<String, dynamic>> get _free => [
    for (final p in widget.options.pages)
      if (!asBool(p['used'])) p,
  ];

  String get _pageLabel {
    for (final p in widget.options.pages) {
      if (p['key'] == _pageKey) return '${p['label']} ($_pageKey)';
    }
    return _pageKey.isEmpty ? '' : '${_h['label'] ?? _pageKey} ($_pageKey)';
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  String? _error(String f) => _errors[f]?.first;

  /// The website's own suggested copy for a page.
  void _applyDefaults(String key) {
    final d = widget.options.defaults[key];
    if (d == null) return;
    _c['eyebrow']!.text = asStr(d['eyebrow']) ?? '';
    _c['title']!.text = asStr(d['title']) ?? '';
    _c['description']!.text = asStr(d['description']) ?? '';
    _c['meta_title']!.text = asStr(d['meta_title']) ?? '';
    _c['meta_description']!.text = asStr(d['meta_description']) ?? '';
    final pts = asMapList(d['points']);
    for (var i = 0; i < 4; i++) {
      final p = i < pts.length ? pts[i] : const <String, dynamic>{};
      _c['icon$i']!.text = asStr(p['icon']) ?? '';
      _c['ptitle$i']!.text = asStr(p['title']) ?? '';
      _c['ptext$i']!.text = asStr(p['text']) ?? '';
    }
  }

  Future<void> _pickPage() async {
    FocusScope.of(context).unfocus();
    final free = _free;
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text('Page', style: AdmText.title())),
              for (final p in free)
                ListTile(
                  title: Text('${p['label']} (${p['key']})'),
                  trailing: _pageKey == p['key']
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(c, '${p['key']}'),
                ),
            ],
          ),
        ),
      ),
    );
    if (v != null && mounted && v != _pageKey) {
      _change(() {
        _pageKey = v;
        _errors.remove('page_key');
        _applyDefaults(v);
      });
    }
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (x == null || !mounted) return;
    _change(() {
      _picked = x.path;
      _errors.remove('background_image');
    });
  }

  String _text(String f) => _c[f]!.text.trim();

  String? _check() {
    if (_pageKey.isEmpty) return 'Please choose the page.';
    if (_text('title').isEmpty) return 'Please enter the title.';
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final problem = _check();
    if (problem != null) {
      setState(() => _note = problem);
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _note = null;
    });
    final points = [
      for (var i = 0; i < 4; i++)
        if (_text('ptitle$i').isNotEmpty)
          {
            'icon': _text('icon$i'),
            'title': _text('ptitle$i'),
            'text': _text('ptext$i'),
          },
    ];
    try {
      final m = await ref.read(pageHeroesRepoProvider).save(_id, {
        'page_key': _pageKey,
        'eyebrow': _text('eyebrow'),
        'title': _text('title'),
        'description': _text('description'),
        'points': jsonEncode(points),
        'meta_title': _text('meta_title'),
        'meta_description': _text('meta_description'),
        'is_published': _published ? '1' : '0',
      }, image: _picked);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final first = e.errors.values.isEmpty
          ? null
          : e.errors.values.first.first;
      setState(() {
        _busy = false;
        _errors = {...e.errors};
        _note = first ?? e.friendly;
      });
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this page hero?'),
        content: Text(
          '${_h['label']} will use the website\'s default text until a hero is added again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final m = await ref.read(pageHeroesRepoProvider).delete(_id!);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('What you typed here has not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _dirty = false);
      nav.pop();
    }
  }

  Widget _input(
    String f,
    String label, {
    int lines = 1,
    String? error,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    lines: lines,
    capitalization: cap,
    enabled: _writable,
    errorText: error ?? _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: AdmPanel(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          children: [
            Row(
              children: [
                AdmIconTile(icon, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: AdmText.title()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      );

  Widget _picture() {
    final saved = asStr(_h['image_url']);
    final Widget image;
    if (_picked != null) {
      image = Image.file(File(_picked!), fit: BoxFit.cover);
    } else if (saved != null) {
      image = Image.network(
        saved,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Center(child: Icon(Icons.image_not_supported_outlined)),
      );
    } else {
      image = const Center(child: Icon(Icons.image_outlined, size: 32));
    }
    final has = _picked != null || saved != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Banner picture (optional)', style: AdmText.label()),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: 1280 / 324,
              child: ColoredBox(color: Adm.line, child: image),
            ),
          ),
          if (_writable)
            TextButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(has ? 'Change picture' : 'Choose picture'),
              onPressed: _pickImage,
            ),
          if (_error('background_image') != null)
            Text(_error('background_image')!, style: AdmText.small(Adm.bad)),
          Text(
            'Best at 1280 × 324. JPG, PNG or WebP, up to 2 MB. Without one the website\'s default banner shows.',
            style: AdmText.small(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _leave();
    },
    child: Scaffold(
      bottomNavigationBar: _writable
          ? AdmBottomBar(
              note: _note,
              child: AdmButton(
                label: _edit ? 'Save changes' : 'Save page hero',
                busy: _busy,
                onPressed: _save,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: _edit
                ? (_writable ? 'Edit page hero' : 'Page hero')
                : 'Add page hero',
            subtitle: _edit ? asStr(_h['label']) : null,
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            bottom: 14,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _section('Page', Icons.web_rounded, [
                    AdmSelect(
                      label: 'Page',
                      value: _pageLabel.isEmpty ? null : _pageLabel,
                      errorText: _error('page_key'),
                      onTap: _writable && !_edit ? _pickPage : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        _edit
                            ? 'The page cannot change after it is made.'
                            : 'Only pages without a hero are listed. Choosing one fills the website\'s suggested text, which you can edit.',
                        style: AdmText.small(),
                      ),
                    ),
                  ]),
                  _section('Heading', Icons.title_rounded, [
                    _input('eyebrow', 'Small line above the title (optional)'),
                    _input('title', 'Title', cap: TextCapitalization.words),
                    _input(
                      'description',
                      'Lead under the title (optional)',
                      lines: 3,
                      cap: TextCapitalization.sentences,
                    ),
                  ]),
                  _section('Highlights', Icons.checklist_rounded, [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Up to four. A point with no title is left out.',
                        style: AdmText.small(),
                      ),
                    ),
                    for (var i = 0; i < 4; i++) ...[
                      _input('ptitle$i', 'Point ${i + 1} title'),
                      _input('ptext$i', 'Point ${i + 1} text'),
                      _input('icon$i', 'Point ${i + 1} icon key (e.g. quiz)'),
                    ],
                  ]),
                  _section('Banner', Icons.image_rounded, [_picture()]),
                  _section('Search engines', Icons.search_rounded, [
                    _input('meta_title', 'Browser tab title'),
                    _input('meta_description', 'Search snippet', lines: 3),
                  ]),
                  _section('Other', Icons.tune_rounded, [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Published', style: AdmText.body()),
                      subtitle: Text(
                        'A draft is not used on the website.',
                        style: AdmText.small(),
                      ),
                      value: _published,
                      onChanged: _writable
                          ? (v) => _change(() => _published = v)
                          : null,
                    ),
                  ]),
                  if (_edit && widget.can.delete) ...[
                    const SizedBox(height: 20),
                    AdmButton(
                      label: 'Delete page hero',
                      icon: Icons.delete_outline_rounded,
                      onPressed: _delete,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
