import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';

class _Item {
  _Item(Map<String, dynamic> j)
    : raw = Map<String, dynamic>.from(j),
      title = TextEditingController(text: asStr(j['title']) ?? ''),
      subtitle = TextEditingController(text: asStr(j['subtitle']) ?? ''),
      body = TextEditingController(text: asStr(j['body']) ?? ''),
      imageUrl = asStr(j['image_url']);
  final Map<String, dynamic> raw;
  final TextEditingController title;
  final TextEditingController subtitle;
  final TextEditingController body;
  final String? imageUrl;
  String? newPath;

  void dispose() {
    title.dispose();
    subtitle.dispose();
    body.dispose();
  }
}

class _Section {
  _Section(Map<String, dynamic> j)
    : heading = TextEditingController(text: asStr(j['heading']) ?? ''),
      kind = asStr(j['kind']) ?? 'text',
      body = TextEditingController(text: asStr(j['body']) ?? ''),
      items = [for (final i in asMapList(j['items'])) _Item(i)];
  final TextEditingController heading;
  String kind;
  final TextEditingController body;
  final List<_Item> items;

  void dispose() {
    heading.dispose();
    body.dispose();
    for (final i in items) {
      i.dispose();
    }
  }
}

/// The Ceremony tab of a contest: the award-ceremony page the public sees.
class CeremonyScreen extends ConsumerWidget {
  const CeremonyScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contestCeremonyProvider(id));
    return Scaffold(
      appBar: async.value == null
          ? AppBar(title: const Text('Ceremony'))
          : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: (d) => _Form(id: id, name: name, data: d),
        errorText: 'Could not load the ceremony page.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestCeremonyProvider(id)),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.id, required this.name, required this.data});
  final int id;
  final String name;
  final Map<String, dynamic> data;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _c = asMap(widget.data['ceremony']);
  late final _title = TextEditingController(text: asStr(_c['title']) ?? '');
  late final _venue = TextEditingController(text: asStr(_c['venue']) ?? '');
  late final _intro = TextEditingController(text: asStr(_c['intro']) ?? '');
  late String? _date = asStr(_c['ceremony_date']);
  late bool _published = asBool(_c['is_published']);
  late final List<_Section> _sections = [
    for (final s in asMapList(_c['sections'])) _Section(s),
  ];
  String? _heroPath;
  bool _busy = false;
  bool _dirty = false;
  String? _note;

  bool get _canEdit => asBool(asMap(widget.data['can'])['edit']);
  int get _maxSections => asInt(asMap(widget.data['limits'])['sections']) ?? 20;
  int get _maxItems => asInt(asMap(widget.data['limits'])['items']) ?? 24;

  static const _kinds = [
    ('text', 'Text'),
    ('gallery', 'Photo gallery'),
    ('testimonials', 'Testimonials'),
  ];

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _venue, _intro]) {
      c.addListener(_touch);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _intro.dispose();
    for (final s in _sections) {
      s.dispose();
    }
    super.dispose();
  }

  void _touch() {
    if (!_dirty && mounted) setState(() => _dirty = true);
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date ?? '') ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) {
      _change(
        () => _date =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      );
    }
  }

  Future<String?> _pickImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      imageQuality: 85,
    );
    return x?.path;
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _note = null;
    });
    final files = <String, String>{};
    if (_heroPath != null) files['hero_image'] = _heroPath!;
    final rows = <Map<String, dynamic>>[];
    for (var i = 0; i < _sections.length; i++) {
      final s = _sections[i];
      final items = <Map<String, dynamic>>[];
      for (var j = 0; j < s.items.length; j++) {
        final it = s.items[j];
        items.add({
          if (it.raw['image'] != null) 'image': it.raw['image'],
          'title': it.title.text.trim(),
          'subtitle': it.subtitle.text.trim(),
          'body': it.body.text.trim(),
        });
        if (it.newPath != null) files['item_images[${i}_$j]'] = it.newPath!;
      }
      rows.add({
        'heading': s.heading.text.trim(),
        'kind': s.kind,
        'body': s.body.text,
        'items': items,
      });
    }
    try {
      final m = await ref.read(contestsRepoProvider).saveCeremony(widget.id, {
        'title': _title.text.trim(),
        if (_date != null) 'ceremony_date': _date,
        'venue': _venue.text.trim(),
        'intro': _intro.text.trim(),
        'is_published': _published ? '1' : '0',
        'sections': jsonEncode(rows),
      }, files);
      if (!mounted) return;
      showToast(context, m);
      ref.invalidate(contestCeremonyProvider(widget.id));
      setState(() => _dirty = false);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final first = e.errors.values.isEmpty
          ? null
          : e.errors.values.first.first;
      setState(() {
        _busy = false;
        _note = first ?? e.friendly;
      });
    }
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('What you changed here has not been saved.'),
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

  Widget _field(
    String label,
    TextEditingController c, {
    int lines = 1,
    int? max, // the server checks the length
    ValueChanged<String>? onChanged,
  }) => AdmInput(
    label: label,
    controller: c,
    lines: lines,
    enabled: _canEdit,
    onChanged: onChanged ?? (_) => _touch(),
  );

  @override
  Widget build(BuildContext context) {
    final heroUrl = asStr(_c['hero_image_url']);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: _canEdit
            ? AdmBottomBar(
                note: _note,
                child: AdmButton(
                  label: 'Save ceremony page',
                  busy: _busy,
                  onPressed: _save,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: 'Ceremony',
              subtitle: widget.name,
              bottom: 14,
              leading: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_canEdit)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Your role can see this page but not change it.',
                        ),
                      ),
                    const SizedBox(height: 16),
                    AdmPanel(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                      children: [
                        _field('Title', _title, max: 180),
                        AdmSelect(
                          label: 'Date',
                          value: _date,
                          onTap: _canEdit ? _pickDate : null,
                        ),
                        _field('Venue', _venue, max: 180),
                        _field('Intro', _intro, lines: 4, max: 5000),
                        if (_heroPath != null || heroUrl != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _heroPath != null
                                  ? const SizedBox(
                                      height: 60,
                                      child: Center(
                                        child: Text('New picture chosen'),
                                      ),
                                    )
                                  : Image.network(
                                      heroUrl!,
                                      height: 140,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox(height: 60),
                                    ),
                            ),
                          ),
                        if (_canEdit)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final p = await _pickImage();
                                if (p != null) _change(() => _heroPath = p);
                              },
                              icon: const Icon(Icons.image_rounded),
                              label: Text(
                                heroUrl == null && _heroPath == null
                                    ? 'Add cover picture'
                                    : 'Change cover picture',
                              ),
                            ),
                          ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Published', style: AdmText.body()),
                          subtitle: Text(
                            'Show this page to the public.',
                            style: AdmText.small(),
                          ),
                          value: _published,
                          onChanged: _canEdit
                              ? (v) => _change(() => _published = v)
                              : null,
                        ),
                      ],
                    ),
                    const AdmHeading('Sections'),
                    for (var i = 0; i < _sections.length; i++) _section(i),
                    if (_canEdit && _sections.length < _maxSections)
                      OutlinedButton.icon(
                        onPressed: () => _change(
                          () => _sections.add(_Section({'kind': 'text'})),
                        ),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add section'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(int i) {
    final s = _sections[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdmPanel(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        children: [
          Row(
            children: [
              Expanded(child: Text('Section ${i + 1}', style: AdmText.title())),
              if (_canEdit)
                IconButton(
                  tooltip: 'Remove section',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () =>
                      _change(() => _sections.removeAt(i).dispose()),
                ),
            ],
          ),
          _field('Heading', s.heading, max: 200),
          Wrap(
            spacing: 8,
            children: [
              for (final k in _kinds)
                ChoiceChip(
                  label: Text(k.$2),
                  selected: s.kind == k.$1,
                  onSelected: _canEdit
                      ? (_) => _change(() => s.kind = k.$1)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (s.kind == 'text') _field('Text', s.body, lines: 5),
          if (s.kind != 'text') ...[
            for (var j = 0; j < s.items.length; j++) _item(s, j),
            if (_canEdit && s.items.length < _maxItems)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _change(() => s.items.add(_Item({}))),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    s.kind == 'gallery' ? 'Add photo' : 'Add testimonial',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _item(_Section s, int j) {
    final it = s.items[j];
    final gallery = s.kind == 'gallery';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Adm.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          _field(gallery ? 'Caption' : 'Name', it.title),
          if (!gallery) _field('School', it.subtitle),
          if (!gallery) _field('Quote', it.body, lines: 3),
          if (gallery)
            Row(
              children: [
                if (it.newPath != null)
                  const Expanded(child: Text('New photo chosen'))
                else if (it.imageUrl != null)
                  Image.network(
                    it.imageUrl!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const SizedBox(width: 64, height: 64),
                  )
                else
                  const Expanded(child: Text('No photo yet')),
                const Spacer(),
                if (_canEdit)
                  TextButton(
                    onPressed: () async {
                      final p = await _pickImage();
                      if (p != null) _change(() => it.newPath = p);
                    },
                    child: Text(
                      it.imageUrl == null && it.newPath == null
                          ? 'Add photo'
                          : 'Change',
                    ),
                  ),
              ],
            ),
          if (_canEdit)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Adm.bad),
                onPressed: () => _change(() => s.items.removeAt(j).dispose()),
                child: const Text('Remove'),
              ),
            ),
        ],
      ),
    );
  }
}
