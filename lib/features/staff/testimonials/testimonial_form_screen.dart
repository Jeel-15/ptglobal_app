import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'testimonials_data.dart';

/// The website's Add / Edit testimonial window: a quote card (name, role, text,
/// rating) or an image / video card (title, video link), with a picture, the
/// order and whether it shows on the website. A role that may not edit sees it
/// read-only.
class TestimonialFormScreen extends ConsumerStatefulWidget {
  const TestimonialFormScreen({super.key, this.testimonial, required this.can});
  final Map<String, dynamic>? testimonial;
  final TestimonialCan can;

  @override
  ConsumerState<TestimonialFormScreen> createState() => _FormState();
}

class _FormState extends ConsumerState<TestimonialFormScreen> {
  late final Map<String, dynamic> _t = widget.testimonial ?? const {};
  late final Map<String, TextEditingController> _c = {
    'name': TextEditingController(text: asStr(_t['name']) ?? ''),
    'role': TextEditingController(text: asStr(_t['role']) ?? ''),
    'description': TextEditingController(text: asStr(_t['description']) ?? ''),
    'rating': TextEditingController(
      text: _t['rating'] == null ? '' : '${_t['rating']}',
    ),
    'media_title': TextEditingController(text: asStr(_t['media_title']) ?? ''),
    'video_url': TextEditingController(text: asStr(_t['video_url']) ?? ''),
    'sort_order': TextEditingController(
      text: '${asInt(_t['sort_order']) ?? 0}',
    ),
  };
  late String _kind = asStr(_t['kind']) ?? 'quote';
  late bool _published = widget.testimonial == null
      ? true
      : asBool(_t['published']);
  String? _picked;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.testimonial != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  bool get _quote => _kind == 'quote';
  int? get _id => asInt(_t['id']);
  String? get _saved => asStr(_t['image_url']);
  bool get _hasSavedPicture => asBool(_t['has_image']);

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

  Future<void> _pickKind() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('Card type', style: AdmText.title())),
            for (final o in const [
              ('quote', 'Quote card'),
              ('media', 'Image / video card'),
            ])
              ListTile(
                title: Text(o.$2),
                trailing: _kind == o.$1
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, o.$1),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => _kind = v);
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (x == null || !mounted) return;
    _change(() {
      _picked = x.path;
      _errors.remove('image');
    });
  }

  String _text(String f) => _c[f]!.text.trim();

  String? _check() {
    if (_quote) {
      if (_text('name').isEmpty) return 'Please enter the name.';
      if (_text('role').isEmpty) return 'Please enter the role.';
      if (_text('description').isEmpty) return 'Please enter the testimonial.';
      final r = double.tryParse(_text('rating'));
      if (r == null || r < 1 || r > 5) return 'Rating must be from 1 to 5.';
    } else {
      final v = _text('video_url');
      if (v.isNotEmpty && !v.startsWith('http')) {
        return 'The video link must start with http:// or https://.';
      }
      if (!_edit && _picked == null) return 'Please choose a picture.';
    }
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
    try {
      final m = await ref.read(testimonialsRepoProvider).save(_id, {
        'kind': _kind,
        if (_quote) ...{
          'name': _text('name'),
          'role': _text('role'),
          'description': _text('description'),
          'rating': _text('rating'),
        } else ...{
          'media_title': _text('media_title'),
          'video_url': _text('video_url'),
        },
        'sort_order': _text('sort_order').isEmpty ? '0' : _text('sort_order'),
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
        title: const Text('Delete this testimonial?'),
        content: Text('${_t['title']} is removed from the website.'),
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
      final m = await ref.read(testimonialsRepoProvider).delete(_id!);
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
    TextInputType? keyboard,
    int? digits,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    lines: lines,
    keyboard: keyboard,
    digits: digits,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  Widget _picture() {
    final saved = _hasSavedPicture ? _saved : null;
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
          Text(
            _quote ? 'Picture (optional)' : 'Picture',
            style: AdmText.label(),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: ColoredBox(color: Adm.line, child: image),
            ),
          ),
          if (_writable)
            TextButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(has ? 'Change picture' : 'Choose picture'),
              onPressed: _pickImage,
            ),
          if (_error('image') != null)
            Text(_error('image')!, style: AdmText.small(Adm.bad)),
          Text('JPG or PNG, up to 2 MB.', style: AdmText.small()),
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
                label: _edit ? 'Save changes' : 'Save testimonial',
                busy: _busy,
                onPressed: _save,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: _edit
                ? (_writable ? 'Edit testimonial' : 'Testimonial')
                : 'Add testimonial',
            subtitle: _edit ? asStr(_t['title']) : null,
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            bottom: 14,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdmPanel(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    children: [
                      AdmSelect(
                        label: 'Card type',
                        value: _quote ? 'Quote card' : 'Image / video card',
                        errorText: _error('kind'),
                        onTap: _writable ? _pickKind : null,
                      ),
                      if (_quote) ...[
                        _input('name', 'Name', cap: TextCapitalization.words),
                        _input('role', 'Role', cap: TextCapitalization.words),
                        _input(
                          'description',
                          'Testimonial',
                          lines: 4,
                          cap: TextCapitalization.sentences,
                        ),
                        _input(
                          'rating',
                          'Rating (1 to 5)',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ] else ...[
                        _input(
                          'media_title',
                          'Title (optional)',
                          cap: TextCapitalization.sentences,
                        ),
                        _input(
                          'video_url',
                          'Video link (optional)',
                          keyboard: TextInputType.url,
                        ),
                      ],
                      _picture(),
                      _input(
                        'sort_order',
                        'Order (0 shows first)',
                        keyboard: TextInputType.number,
                        digits: 4,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Published', style: AdmText.body()),
                        subtitle: Text(
                          'Shows on the website.',
                          style: AdmText.small(),
                        ),
                        value: _published,
                        onChanged: _writable
                            ? (v) => _change(() => _published = v)
                            : null,
                      ),
                    ],
                  ),
                  if (_edit && widget.can.delete) ...[
                    const SizedBox(height: 20),
                    AdmButton(
                      label: 'Delete testimonial',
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
