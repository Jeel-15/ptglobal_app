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
import 'blog_posts_data.dart';

/// The website's Add / Edit blog post page, plus Approve / Reject for a post
/// that an educator sent for review. A role that may not edit sees the post
/// read-only (and still gets Approve / Reject if it holds those permissions).
class BlogPostFormScreen extends ConsumerWidget {
  const BlogPostFormScreen({
    super.key,
    this.id,
    required this.can,
    required this.statuses,
  });
  final int? id;
  final BlogCan can;
  final List<Map<String, dynamic>> statuses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return _Form(post: null, can: can, statuses: statuses);
    final async = ref.watch(blogPostProvider(id!));
    return async.when(
      data: (p) => _Form(post: p, can: can, statuses: statuses),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Blog post')),
        body: const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Blog post')),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(blogPostProvider(id!)),
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.post, required this.can, required this.statuses});
  final Map<String, dynamic>? post;
  final BlogCan can;
  final List<Map<String, dynamic>> statuses;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

List<String> _strs(Object? v) => [
  if (v is List)
    for (final x in v) '$x',
];

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _p = widget.post ?? const {};

  static const _textFields = [
    'title',
    'slug',
    'category',
    'excerpt',
    'read_minutes',
    'author_name',
    'author_role',
    'bio',
    'box_title',
    'box_text',
    'box_note',
    'after',
    'pull',
    'later',
    'meta_title',
    'meta_description',
  ];
  late final Map<String, TextEditingController> _c = {
    for (final f in _textFields)
      f: TextEditingController(
        text: f == 'category' && widget.post == null
            ? 'Insights'
            : (_p[f] == null ? '' : '${_p[f]}'),
      ),
  };
  late final Map<String, List<TextEditingController>> _lists = {
    for (final k in ['lead', 'points_left', 'points_right', 'close'])
      k: [for (final s in _strs(_p[k])) TextEditingController(text: s)],
  };
  late final List<String> _tags = _strs(_p['tags']);
  final _tagBox = TextEditingController();
  late String _status = asStr(_p['status']) ?? 'draft';

  /// Pictures chosen on this phone, by the website's field name.
  final Map<String, String> _picked = {};
  List<String> _grid = [];

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.post != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_p['id']);
  bool get _pending => asStr(_p['status']) == 'pending_review';

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final l in _lists.values) {
      for (final c in l) {
        c.dispose();
      }
    }
    _tagBox.dispose();
    super.dispose();
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  String? _error(String f) => _errors[f]?.first;

  String _statusWord(String k) =>
      widget.statuses
          .where((s) => s['key'] == k)
          .map((s) => '${s['label']}')
          .firstOrNull ??
      k;

  Future<void> _pickStatus() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('Status', style: AdmText.title())),
            for (final s in widget.statuses)
              ListTile(
                title: Text('${s['label']}'),
                trailing: _status == s['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${s['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => _status = v);
  }

  Future<void> _pickPicture(String field) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (x == null || !mounted) return;
    _change(() {
      _picked[field] = x.path;
      _errors.remove(field);
    });
  }

  Future<void> _pickGrid() async {
    final xs = await ImagePicker().pickMultiImage(imageQuality: 90, limit: 6);
    if (xs.isEmpty || !mounted) return;
    _change(() => _grid = [for (final x in xs.take(6)) x.path]);
  }

  void _addTag() {
    final t = _tagBox.text.trim();
    if (t.isEmpty || _tags.contains(t)) {
      _tagBox.clear();
      return;
    }
    _change(() {
      _tags.add(t);
      _tagBox.clear();
    });
  }

  String? _check() {
    final slug = _c['slug']!.text.trim();
    if (_c['title']!.text.trim().isEmpty) return 'Please enter a title.';
    if (_c['category']!.text.trim().isEmpty) return 'Please enter a category.';
    if (slug.isNotEmpty &&
        !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug)) {
      return 'Slug may only contain lowercase letters, numbers, and hyphens.';
    }
    final mins = _c['read_minutes']!.text.trim();
    if (mins.isNotEmpty) {
      final n = int.tryParse(mins);
      if (n == null || n < 1 || n > 60) return 'Read minutes must be 1 to 60.';
    }
    if (_tags.length > 10) return 'You can add up to 10 tags.';
    return null;
  }

  List<String> _rows(String k) => [
    for (final c in _lists[k]!)
      if (c.text.trim().isNotEmpty) c.text.trim(),
  ];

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
      final fields = <String, String>{
        for (final f in _textFields) f: _c[f]!.text.trim(),
        'status': _status,
        'lead_json': jsonEncode(_rows('lead')),
        'points_left_json': jsonEncode(_rows('points_left')),
        'points_right_json': jsonEncode(_rows('points_right')),
        'close_json': jsonEncode(_rows('close')),
        'tags_json': jsonEncode(_tags),
      };
      final files = <String, String>{
        ..._picked,
        for (var i = 0; i < _grid.length; i++) 'grid_images[$i]': _grid[i],
      };
      final m = await ref.read(blogPostsRepoProvider).save(_id, fields, files);
      if (!mounted) return;
      if (_id != null) ref.invalidate(blogPostProvider(_id!));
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

  Future<void> _decide({required bool approve}) async {
    final nav = Navigator.of(context);
    final reasonBox = TextEditingController();
    var missing = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(approve ? 'Approve this post?' : 'Reject this post?'),
          content: approve
              ? const Text('It is published and the sender is told by email.')
              : TextField(
                  controller: reasonBox,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Reason (sent to the educator)',
                    errorText: missing ? 'Please enter the reason.' : null,
                  ),
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (!approve && reasonBox.text.trim().isEmpty) {
                  set(() => missing = true);
                  return;
                }
                Navigator.pop(c, true);
              },
              style: approve
                  ? null
                  : TextButton.styleFrom(foregroundColor: Adm.bad),
              child: Text(approve ? 'Approve' : 'Reject'),
            ),
          ],
        ),
      ),
    );
    final reason = reasonBox.text.trim();
    if (ok != true || !mounted) return;
    try {
      final repo = ref.read(blogPostsRepoProvider);
      final m = approve
          ? await repo.approve(_id!)
          : await repo.reject(_id!, reason);
      if (!mounted) return;
      ref.invalidate(blogPostProvider(_id!));
      showToast(context, m);
      setState(() => _dirty = false);
      nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this blog post?'),
        content: Text('${_p['title']} is removed from the list.'),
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
      final m = await ref.read(blogPostsRepoProvider).delete(_id!);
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

  /// A list of paragraphs / points: one box each, add and remove.
  Widget _repeat(String key, String label, String noun) {
    final rows = _lists[key]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AdmText.label()),
        for (var i = 0; i < rows.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AdmInput(
                  label: '$noun ${i + 1}',
                  controller: rows[i],
                  lines: 3,
                  capitalization: TextCapitalization.sentences,
                  enabled: _writable,
                  onChanged: (_) => _change(() {}),
                ),
              ),
              if (_writable)
                IconButton(
                  tooltip: 'Remove $noun ${i + 1}',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => _change(() => rows.removeAt(i).dispose()),
                ),
            ],
          ),
        if (_writable)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: Text('Add ${noun.toLowerCase()}'),
              onPressed: () => _change(() => rows.add(TextEditingController())),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// One picture: the saved one, or the one just chosen on the phone.
  Widget _pic(String field, String label, String savedKey) {
    final saved = asStr(_p[savedKey]);
    final picked = _picked[field];
    final Widget image = picked != null
        ? Image.file(File(picked), fit: BoxFit.cover)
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
          Text(label, style: AdmText.label()),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 130,
              width: double.infinity,
              child: ColoredBox(color: Adm.line, child: image),
            ),
          ),
          if (_writable)
            TextButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                picked != null || saved != null
                    ? 'Change picture'
                    : 'Choose picture',
              ),
              onPressed: () => _pickPicture(field),
            ),
          if (_error(field) != null)
            Text(_error(field)!, style: AdmText.small(Adm.bad)),
        ],
      ),
    );
  }

  Widget _gridPics() {
    final saved = _strs(_p['grid_urls']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Grid pictures (up to 6)', style: AdmText.label()),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (_grid.isNotEmpty)
                for (final g in _grid)
                  _thumb(Image.file(File(g), fit: BoxFit.cover))
              else
                for (final u in saved)
                  _thumb(
                    Image.network(
                      u,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.image_not_supported_outlined),
                    ),
                  ),
            ],
          ),
          if (_writable)
            TextButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _grid.isNotEmpty || saved.isNotEmpty
                    ? 'Choose again'
                    : 'Choose pictures',
              ),
              onPressed: _pickGrid,
            ),
          if (_grid.isEmpty && saved.isNotEmpty && _writable)
            Text(
              'Choosing new pictures replaces all of these.',
              style: AdmText.small(),
            ),
          if (_error('grid_images') != null)
            Text(_error('grid_images')!, style: AdmText.small(Adm.bad)),
        ],
      ),
    );
  }

  Widget _thumb(Widget image) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      width: 72,
      height: 72,
      child: ColoredBox(color: Adm.line, child: image),
    ),
  );

  Widget _tagsField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Tags', style: AdmText.label()),
      if (_tags.isNotEmpty)
        Wrap(
          spacing: 6,
          children: [
            for (final t in _tags)
              InputChip(
                label: Text(t),
                onDeleted: _writable
                    ? () => _change(() => _tags.remove(t))
                    : null,
              ),
          ],
        ),
      if (_writable)
        AdmInput(
          label: 'Type a tag and press done',
          controller: _tagBox,
          errorText: _error('tags') ?? _error('tags.0'),
          onChanged: (_) {},
          onSubmitted: (_) => _addTag(),
        ),
    ],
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
    final canApprove = _edit && _pending && widget.can.approve;
    final canReject = _edit && _pending && widget.can.reject;
    final showBar = _writable || canApprove || canReject;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: showBar
            ? AdmBottomBar(
                note: _note,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_writable)
                      AdmButton(
                        label: _edit ? 'Save changes' : 'Save blog post',
                        busy: _busy,
                        onPressed: _save,
                      ),
                    if (canApprove || canReject) ...[
                      if (_writable) const SizedBox(height: 8),
                      Row(
                        children: [
                          if (canReject)
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _decide(approve: false),
                                child: const Text('Reject'),
                              ),
                            ),
                          if (canApprove && canReject) const SizedBox(width: 8),
                          if (canApprove)
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _decide(approve: true),
                                child: const Text('Approve'),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: _edit
                  ? (_writable ? 'Edit blog post' : 'Blog post')
                  : 'Add blog post',
              subtitle: _edit ? asStr(_p['title']) : null,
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
                    if (_edit &&
                        asStr(_p['status']) == 'rejected' &&
                        (asStr(_p['rejection_reason']) ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: AdmPanel(
                          children: [
                            AdmDetail(
                              icon: Icons.info_outline_rounded,
                              label: 'Rejected because',
                              value: '${_p['rejection_reason']}',
                            ),
                          ],
                        ),
                      ),
                    if (_edit && _p['by_educator'] == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: AdmPanel(
                          children: [
                            AdmDetail(
                              icon: Icons.person_outline_rounded,
                              label: 'Sent by',
                              value: '${_p['source']}',
                            ),
                          ],
                        ),
                      ),
                    _section('Post', Icons.article_rounded, [
                      _input(
                        'title',
                        'Title',
                        cap: TextCapitalization.sentences,
                      ),
                      _input('slug', 'Slug (optional)'),
                      _input(
                        'category',
                        'Category',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'excerpt',
                        'Short summary (optional)',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _tagsField(),
                      AdmSelect(
                        label: 'Status',
                        value: _statusWord(_status),
                        errorText: _error('status'),
                        onTap: _writable ? _pickStatus : null,
                      ),
                      _input(
                        'read_minutes',
                        'Read minutes (optional)',
                        keyboard: TextInputType.number,
                      ),
                    ]),
                    _section('Pictures', Icons.image_rounded, [
                      _pic('cover_image', 'Cover picture', 'cover_url'),
                      _pic('hero_image', 'Top picture', 'hero_url'),
                      _pic('side_image', 'Side picture', 'side_url'),
                      _gridPics(),
                    ]),
                    _section('Author', Icons.person_rounded, [
                      _input(
                        'author_name',
                        'Author name',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'author_role',
                        'Author role',
                        cap: TextCapitalization.sentences,
                      ),
                      _pic('author_photo', 'Author photo', 'author_photo_url'),
                      _input(
                        'bio',
                        'Author bio (shown under the article)',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                    ]),
                    _section('Article', Icons.notes_rounded, [
                      _repeat('lead', 'Opening paragraphs', 'Paragraph'),
                      _input('box_title', 'Box title'),
                      _input(
                        'box_text',
                        'Box text',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _repeat('points_left', 'Points, left column', 'Point'),
                      _repeat('points_right', 'Points, right column', 'Point'),
                      _input(
                        'box_note',
                        'Box note',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'after',
                        'Text after the box',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'pull',
                        'Pull quote',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'later',
                        'Text after the quote',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _repeat('close', 'Closing paragraphs', 'Paragraph'),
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
                        label: 'Delete blog post',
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
