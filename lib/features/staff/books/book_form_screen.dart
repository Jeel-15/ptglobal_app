import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'book_purchases_screen.dart';
import 'books_data.dart';

/// The website's Add / Edit book page: the book, its fee, the cover picture
/// and the PDF readers open. Editing also opens who bought it. A role that may
/// not edit sees the book read-only.
class BookFormScreen extends ConsumerWidget {
  const BookFormScreen({
    super.key,
    this.id,
    required this.can,
    required this.lists,
  });
  final int? id;
  final BookCan can;
  final BookLists lists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return _Form(book: null, can: can, lists: lists);
    final async = ref.watch(bookProvider(id!));
    return async.when(
      data: (b) => _Form(book: b, can: can, lists: lists),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Book')),
        body: const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Book')),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(bookProvider(id!)),
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.book, required this.can, required this.lists});
  final Map<String, dynamic>? book;
  final BookCan can;
  final BookLists lists;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _b = widget.book ?? const {};

  static const _textFields = [
    'title',
    'slug',
    'publisher_name',
    'author_name',
    'excerpt',
    'description',
    'price',
    'currency_code',
    'sort_order',
    'meta_title',
    'meta_description',
  ];
  late final Map<String, TextEditingController> _c = {
    for (final f in _textFields)
      f: TextEditingController(
        text: f == 'currency_code' && _b[f] == null
            ? 'INR'
            : f == 'sort_order' && _b[f] == null
            ? '0'
            : f == 'price' && _b[f] is num
            ? _num(_b[f])
            : (_b[f] == null ? '' : '${_b[f]}'),
      ),
  };
  late int? _category = asInt(_b['category_id']);
  late int? _grade = asInt(_b['grade_id']);
  late int? _subject = asInt(_b['subject_id']);
  late String _fee = asStr(_b['fee_type']) ?? 'free';
  late String _status = asStr(_b['status']) ?? 'draft';
  late bool _featured = asBool(_b['is_featured']);

  String? _coverPath;
  (String, String)? _pdf; // path, name
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.book != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_b['id']);
  bool get _hasFile => _pdf != null || asBool(_b['has_file']);

  static String _num(Object? v) {
    final n = (v as num?)?.toDouble() ?? 0;
    return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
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

  String _word(List<Map<String, dynamic>> l, String k) =>
      l.where((o) => o['key'] == k).map((o) => '${o['label']}').firstOrNull ??
      k;

  String? _nameOf(List<Map<String, dynamic>> l, int? id) => l
      .where((o) => asInt(o['id']) == id)
      .map((o) => '${o['name']}')
      .firstOrNull;

  Future<void> _pickKey(
    String title,
    List<Map<String, dynamic>> opts,
    String cur,
    void Function(String) set,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title, style: AdmText.title())),
            for (final o in opts)
              ListTile(
                title: Text('${o['label']}'),
                trailing: cur == o['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${o['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => set(v));
  }

  /// A searchable list of `{id, name}` rows already on the phone.
  Future<void> _pickFrom(
    String title,
    List<Map<String, dynamic>> all,
    int? cur,
    void Function(int) set,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: true,
        selectedId: cur,
        load: (q) async => [
          for (final r in all)
            if ('${r['name']}'.toLowerCase().contains(q.toLowerCase()))
              Opt(asInt(r['id'])!, '${r['name']}'),
        ],
      ),
    );
    if (o != null && mounted) _change(() => set(o.id));
  }

  Future<void> _pickCover() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (x == null || !mounted) return;
    _change(() {
      _coverPath = x.path;
      _errors.remove('cover_image');
    });
  }

  Future<void> _pickPdf() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (picked.isEmpty || !mounted) return;
    final f = picked.first;
    final path = f.path;
    if (path == null) return;
    _change(() {
      _pdf = (path, f.name);
      _errors.remove('book_file');
    });
  }

  String? _check() {
    if (_category == null) return 'Please select a category.';
    if (_c['title']!.text.trim().isEmpty) return 'Please enter the title.';
    if (_fee == 'paid') {
      final p = double.tryParse(_c['price']!.text.trim());
      if (p == null || p < 1 || p > 999999) {
        return 'Enter a price between 1 and 999999 for a paid book.';
      }
      if (_c['currency_code']!.text.trim().length != 3) {
        return 'Currency must be 3 letters, for example INR.';
      }
    }
    if (!_edit && _pdf == null) {
      return 'Upload the PDF that readers will open on the website (no public download).';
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
      String t(String f) => _c[f]!.text.trim();
      final paid = _fee == 'paid';
      final fields = <String, String>{
        'book_category_id': '$_category',
        'title': t('title'),
        'slug': t('slug'),
        'publisher_name': t('publisher_name'),
        'author_name': t('author_name'),
        'excerpt': t('excerpt'),
        'description': t('description'),
        'fee_type': _fee,
        'price': paid ? t('price') : '',
        'currency_code': paid ? t('currency_code').toUpperCase() : '',
        'status': _status,
        'is_featured': _featured ? '1' : '0',
        'sort_order': t('sort_order').isEmpty ? '0' : t('sort_order'),
        'grade_id': _grade == null ? '' : '$_grade',
        'subject_id': _subject == null ? '' : '$_subject',
        'meta_title': t('meta_title'),
        'meta_description': t('meta_description'),
      };
      final files = <String, String>{
        'cover_image': ?_coverPath,
        'book_file': ?_pdf?.$1,
      };
      final m = await ref.read(booksRepoProvider).save(_id, fields, files);
      if (!mounted) return;
      if (_id != null) ref.invalidate(bookProvider(_id!));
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
        title: const Text('Delete this book?'),
        content: Text('${_b['title']} is removed from the list.'),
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
      final m = await ref.read(booksRepoProvider).delete(_id!);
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
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    lines: lines,
    keyboard: keyboard,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  Widget _optional(
    String label,
    String title,
    List<Map<String, dynamic>> all,
    int? value,
    String errorKey,
    void Function(int?) set,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdmSelect(
        label: label,
        value: _nameOf(all, value),
        errorText: _error(errorKey),
        onTap: _writable
            ? () => _pickFrom(title, all, value, (v) => set(v))
            : null,
      ),
      if (value != null && _writable)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _change(() => set(null)),
            child: Text('Clear ${label.toLowerCase()}'),
          ),
        ),
    ],
  );

  Widget _cover() {
    final saved = asStr(_b['cover_url']);
    final Widget image = _coverPath != null
        ? Image.file(File(_coverPath!), fit: BoxFit.cover)
        : saved != null
        ? Image.network(
            saved,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const Center(child: Icon(Icons.image_not_supported_outlined)),
          )
        : const Center(child: Icon(Icons.image_outlined, size: 30));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cover picture (optional)', style: AdmText.label()),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 160,
              width: 120,
              child: ColoredBox(color: Adm.line, child: image),
            ),
          ),
          if (_writable)
            TextButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _coverPath != null || saved != null
                    ? 'Change picture'
                    : 'Choose picture',
              ),
              onPressed: _pickCover,
            ),
          if (_error('cover_image') != null)
            Text(_error('cover_image')!, style: AdmText.small(Adm.bad)),
          Text('JPG or PNG, up to 2 MB.', style: AdmText.small()),
        ],
      ),
    );
  }

  Widget _pdfField() => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _edit ? 'Book PDF' : 'Book PDF (required)',
          style: AdmText.label(),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              _hasFile
                  ? Icons.picture_as_pdf_rounded
                  : Icons.upload_file_rounded,
              color: _hasFile ? Adm.ok : Adm.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _pdf != null
                    ? _pdf!.$2
                    : asBool(_b['has_file'])
                    ? 'A PDF is uploaded'
                    : 'No PDF yet',
                style: AdmText.body(),
              ),
            ),
          ],
        ),
        if (_writable)
          TextButton.icon(
            icon: const Icon(Icons.attach_file_rounded),
            label: Text(_hasFile ? 'Replace PDF' : 'Choose PDF'),
            onPressed: _pickPdf,
          ),
        if (_error('book_file') != null)
          Text(_error('book_file')!, style: AdmText.small(Adm.bad)),
        Text(
          'Readers open it on the website; there is no public download. Up to 50 MB.',
          style: AdmText.small(),
        ),
      ],
    ),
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

  @override
  Widget build(BuildContext context) {
    final l = widget.lists;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: _writable
            ? AdmBottomBar(
                note: _note,
                child: AdmButton(
                  label: _edit ? 'Save changes' : 'Save book',
                  busy: _busy,
                  onPressed: _save,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: _edit ? (_writable ? 'Edit book' : 'Book') : 'Add book',
              subtitle: _edit ? asStr(_b['title']) : null,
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
                    if (_edit && widget.can.purchases)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: AdmPanel(
                          children: [
                            AdmRow(
                              leading: const AdmIconTile(
                                Icons.shopping_bag_rounded,
                              ),
                              title: 'Purchases',
                              subtitle:
                                  '${_b['purchases'] ?? 0} paid · who bought it',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => BookPurchasesScreen(id: _id!),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    _section('Book', Icons.menu_book_rounded, [
                      AdmSelect(
                        label: 'Category',
                        value: _nameOf(l.categories, _category),
                        errorText: _error('book_category_id'),
                        onTap: _writable
                            ? () => _pickFrom(
                                'Category',
                                l.categories,
                                _category,
                                (v) => _category = v,
                              )
                            : null,
                      ),
                      _input('title', 'Title', cap: TextCapitalization.words),
                      _input('slug', 'Slug (optional)'),
                      _input(
                        'author_name',
                        'Author (optional)',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'publisher_name',
                        'Publisher (optional)',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'excerpt',
                        'Short summary (optional)',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'description',
                        'Description (optional)',
                        lines: 6,
                        cap: TextCapitalization.sentences,
                      ),
                      _optional(
                        'Grade',
                        'Grade',
                        l.grades,
                        _grade,
                        'grade_id',
                        (v) => _grade = v,
                      ),
                      _optional(
                        'Subject',
                        'Subject',
                        l.subjects,
                        _subject,
                        'subject_id',
                        (v) => _subject = v,
                      ),
                    ]),
                    _section('Files', Icons.attach_file_rounded, [
                      _cover(),
                      _pdfField(),
                    ]),
                    _section('Fee and publishing', Icons.payments_rounded, [
                      AdmSelect(
                        label: 'Fee',
                        value: _word(l.feeTypes, _fee),
                        errorText: _error('fee_type'),
                        onTap: _writable
                            ? () => _pickKey(
                                'Fee',
                                l.feeTypes,
                                _fee,
                                (v) => _fee = v,
                              )
                            : null,
                      ),
                      if (_fee == 'paid') ...[
                        _input(
                          'price',
                          'Price',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        _input(
                          'currency_code',
                          'Currency (3 letters)',
                          cap: TextCapitalization.characters,
                        ),
                      ],
                      AdmSelect(
                        label: 'Status',
                        value: _word(l.statuses, _status),
                        errorText: _error('status'),
                        onTap: _writable
                            ? () => _pickKey(
                                'Status',
                                l.statuses,
                                _status,
                                (v) => _status = v,
                              )
                            : null,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Featured', style: AdmText.body()),
                        subtitle: Text(
                          'Shown first on the website.',
                          style: AdmText.small(),
                        ),
                        value: _featured,
                        onChanged: _writable
                            ? (v) => _change(() => _featured = v)
                            : null,
                      ),
                      _input(
                        'sort_order',
                        'Sort order',
                        keyboard: TextInputType.number,
                      ),
                    ]),
                    _section('Search engines', Icons.search_rounded, [
                      _input('meta_title', 'Meta title (optional)'),
                      _input(
                        'meta_description',
                        'Meta description (optional)',
                        lines: 3,
                      ),
                    ]),
                    if (_edit && widget.can.delete) ...[
                      const SizedBox(height: 20),
                      AdmButton(
                        label: 'Delete book',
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
}
