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
import 'event_registrations_screen.dart';
import 'events_data.dart';

/// The website's Add / Edit event page. Editing also opens the registrations
/// of the event. A role that may not edit sees the event read-only.
class EventFormScreen extends ConsumerWidget {
  const EventFormScreen({
    super.key,
    this.id,
    required this.can,
    required this.lists,
  });
  final int? id;
  final EventCan can;
  final EventLists lists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return _Form(event: null, can: can, lists: lists);
    final async = ref.watch(eventProvider(id!));
    return async.when(
      data: (e) => _Form(event: e, can: can, lists: lists),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Event')),
        body: const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Event')),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(eventProvider(id!)),
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.event, required this.can, required this.lists});
  final Map<String, dynamic>? event;
  final EventCan can;
  final EventLists lists;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

List<String> _strs(Object? v) => [
  if (v is List)
    for (final x in v) '$x',
];

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// 08 Dec 2026, 14:30
String _pretty(DateTime d) =>
    '${_two(d.day)} ${_months[d.month - 1]} ${d.year}, ${_two(d.hour)}:${_two(d.minute)}';

/// What the website form sends: 2026-12-08T14:30
String _wire(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)}T${_two(d.hour)}:${_two(d.minute)}';

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _e = widget.event ?? const {};

  static const _textFields = [
    'title',
    'slug',
    'excerpt',
    'overview',
    'venue',
    'online_url',
    'price',
    'currency_code',
    'capacity',
    'meta_title',
    'meta_description',
    'closing_note',
  ];
  late final Map<String, TextEditingController> _c = {
    for (final f in _textFields)
      f: TextEditingController(
        text: f == 'currency_code' && (_e[f] == null)
            ? 'INR'
            : (_e[f] == null
                  ? ''
                  : '${_e[f] is double && f == 'price' ? _num(_e[f]) : _e[f]}'),
      ),
  };
  late final Map<String, List<TextEditingController>> _lists = {
    for (final k in ['highlights', 'attend_for'])
      k: [for (final s in _strs(_e[k])) TextEditingController(text: s)],
  };
  late DateTime? _starts = DateTime.tryParse('${_e['starts_input'] ?? ''}');
  late DateTime? _ends = DateTime.tryParse('${_e['ends_input'] ?? ''}');
  late bool _online = asBool(_e['is_online']);
  late String _fee = asStr(_e['fee_type']) ?? 'free';
  late String _status = asStr(_e['status']) ?? 'draft';
  late bool _certificate = asBool(_e['certificate_enabled']);
  late int? _template = asInt(_e['certificate_template_id']);

  final Map<String, String> _picked = {};
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.event != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_e['id']);

  static String _num(Object? v) {
    final n = (v as num?)?.toDouble() ?? 0;
    return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
  }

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

  Future<void> _pickTemplate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('Certificate template', style: AdmText.title()),
            ),
            ListTile(
              title: const Text('Default template'),
              trailing: _template == null
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(c, 0),
            ),
            for (final t in widget.lists.templates)
              ListTile(
                title: Text('${t['name']}'),
                trailing: _template == asInt(t['id'])
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, asInt(t['id'])),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => _template = v == 0 ? null : v);
  }

  Future<DateTime?> _askTime(DateTime? current) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final base = current ?? now;
    final day = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
    );
    if (day == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null) return null;
    return DateTime(day.year, day.month, day.day, time.hour, time.minute);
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

  String? _check() {
    final slug = _c['slug']!.text.trim();
    if (_c['title']!.text.trim().isEmpty) {
      return 'Please enter the event title.';
    }
    if (_starts == null) {
      return 'Please set when the event starts.';
    }
    if (_ends != null && !_ends!.isAfter(_starts!)) {
      return 'End date/time must be after the start.';
    }
    if (!_online && _c['venue']!.text.trim().isEmpty) {
      return 'Enter the venue for an in-person event.';
    }
    if (_online && _c['online_url']!.text.trim().isEmpty) {
      return 'Enter the online meeting link.';
    }
    if (_fee == 'paid' && double.tryParse(_c['price']!.text.trim()) == null) {
      return 'Enter a price for a paid event.';
    }
    final cap = _c['capacity']!.text.trim();
    if (cap.isNotEmpty && (int.tryParse(cap) ?? 0) < 1) {
      return 'Capacity must be 1 or more.';
    }
    if (slug.isNotEmpty &&
        !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug)) {
      return 'Use lowercase letters, numbers, and hyphens only.';
    }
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
      String t(String f) => _c[f]!.text.trim();
      final fields = <String, String>{
        'title': t('title'),
        'slug': t('slug'),
        'excerpt': t('excerpt'),
        'overview': t('overview'),
        'highlights_json': jsonEncode(_rows('highlights')),
        'attend_for_json': jsonEncode(_rows('attend_for')),
        'starts_at': _wire(_starts!),
        'ends_at': _ends == null ? '' : _wire(_ends!),
        'is_online': _online ? '1' : '0',
        'venue': _online ? '' : t('venue'),
        'online_url': _online ? t('online_url') : '',
        'fee_type': _fee,
        'price': _fee == 'paid' ? t('price') : '',
        'currency_code': _fee == 'paid' ? t('currency_code') : '',
        'certificate_enabled': _certificate ? '1' : '0',
        'certificate_template_id': _certificate && _template != null
            ? '$_template'
            : '',
        'capacity': t('capacity'),
        'status': _status,
        'meta_title': t('meta_title'),
        'meta_description': t('meta_description'),
        'closing_note': t('closing_note'),
      };
      final m = await ref.read(eventsRepoProvider).save(_id, fields, _picked);
      if (!mounted) return;
      if (_id != null) ref.invalidate(eventProvider(_id!));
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
        title: const Text('Delete this event?'),
        content: Text('${_e['title']} is removed from the list.'),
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
      final m = await ref.read(eventsRepoProvider).delete(_id!);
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
                  capitalization: TextCapitalization.sentences,
                  enabled: _writable,
                  errorText: _error('$key.$i'),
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

  Widget _pic(String field, String label, String savedKey) {
    final saved = asStr(_e[savedKey]);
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

  Widget _when(
    String label,
    DateTime? value,
    void Function(DateTime?) set, {
    bool clearable = false,
    String? errorKey,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdmSelect(
        label: label,
        value: value == null ? null : _pretty(value),
        errorText: _error(errorKey ?? ''),
        onTap: _writable
            ? () async {
                final d = await _askTime(value);
                if (d != null && mounted) _change(() => set(d));
              }
            : null,
      ),
      if (clearable && value != null && _writable)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _change(() => set(null)),
            child: Text('Clear ${label.toLowerCase()}'),
          ),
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
    final templateWord = _template == null
        ? 'Default template'
        : widget.lists.templates
                  .where((t) => asInt(t['id']) == _template)
                  .map((t) => '${t['name']}')
                  .firstOrNull ??
              'Template #$_template';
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
                  label: _edit ? 'Save changes' : 'Save event',
                  busy: _busy,
                  onPressed: _save,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: _edit ? (_writable ? 'Edit event' : 'Event') : 'Add event',
              subtitle: _edit ? asStr(_e['title']) : null,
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
                    if (_edit && widget.can.registrations)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: AdmPanel(
                          children: [
                            AdmRow(
                              leading: const AdmIconTile(Icons.groups_rounded),
                              title: 'Registrations',
                              subtitle:
                                  '${_e['registered'] ?? 0} registered · who attended',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      EventRegistrationsScreen(id: _id!),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    _section('Event', Icons.event_rounded, [
                      _input(
                        'title',
                        'Event title',
                        cap: TextCapitalization.sentences,
                      ),
                      _input('slug', 'Slug (optional)'),
                      _input(
                        'excerpt',
                        'Short summary (optional)',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'overview',
                        'Overview (optional)',
                        lines: 6,
                        cap: TextCapitalization.sentences,
                      ),
                      _repeat('highlights', 'Highlights', 'Highlight'),
                      _repeat('attend_for', 'Who should attend', 'Audience'),
                      AdmSelect(
                        label: 'Status',
                        value: _word(widget.lists.statuses, _status),
                        errorText: _error('status'),
                        onTap: _writable
                            ? () => _pickKey(
                                'Status',
                                widget.lists.statuses,
                                _status,
                                (v) => _status = v,
                              )
                            : null,
                      ),
                    ]),
                    _section('When and where', Icons.place_rounded, [
                      _when(
                        'Starts',
                        _starts,
                        (d) => _starts = d,
                        errorKey: 'starts_at',
                      ),
                      _when(
                        'Ends (optional)',
                        _ends,
                        (d) => _ends = d,
                        clearable: true,
                        errorKey: 'ends_at',
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Online event', style: AdmText.body()),
                        value: _online,
                        onChanged: _writable
                            ? (v) => _change(() => _online = v)
                            : null,
                      ),
                      if (_online)
                        _input(
                          'online_url',
                          'Meeting link',
                          keyboard: TextInputType.url,
                        )
                      else
                        _input('venue', 'Venue', cap: TextCapitalization.words),
                      _input(
                        'capacity',
                        'Capacity (optional, blank = no limit)',
                        keyboard: TextInputType.number,
                      ),
                    ]),
                    _section('Fee', Icons.payments_rounded, [
                      AdmSelect(
                        label: 'Fee',
                        value: _word(widget.lists.feeTypes, _fee),
                        errorText: _error('fee_type'),
                        onTap: _writable
                            ? () => _pickKey(
                                'Fee',
                                widget.lists.feeTypes,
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
                    ]),
                    _section('Certificate', Icons.workspace_premium_rounded, [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Issue certificates',
                          style: AdmText.body(),
                        ),
                        subtitle: Text(
                          'A student who is marked attended gets one.',
                          style: AdmText.small(),
                        ),
                        value: _certificate,
                        onChanged: _writable
                            ? (v) => _change(() => _certificate = v)
                            : null,
                      ),
                      if (_certificate)
                        AdmSelect(
                          label: 'Certificate template',
                          value: templateWord,
                          errorText: _error('certificate_template_id'),
                          onTap: _writable ? _pickTemplate : null,
                        ),
                    ]),
                    _section('Pictures', Icons.image_rounded, [
                      _pic('banner_image', 'Banner picture', 'banner_url'),
                      _pic('hero_image', 'Top picture', 'hero_url'),
                    ]),
                    _section('More', Icons.tune_rounded, [
                      _input(
                        'closing_note',
                        'Closing note (optional)',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _input('meta_title', 'Meta title (optional)'),
                      _input(
                        'meta_description',
                        'Meta description (optional)',
                        lines: 2,
                      ),
                    ]),
                    if (_edit && widget.can.delete) ...[
                      const SizedBox(height: 20),
                      AdmButton(
                        label: 'Delete event',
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
