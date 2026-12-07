import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/ui.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'campus_profile_data.dart';

/// The website's Campus profile page: the school's or college's own details
/// and the three images printed on its certificates.
class CampusProfileScreen extends ConsumerStatefulWidget {
  const CampusProfileScreen({super.key});

  @override
  ConsumerState<CampusProfileScreen> createState() => _CampusProfileState();
}

class _CampusProfileState extends ConsumerState<CampusProfileScreen> {
  String _campus = '';

  Future<void> _choose(List<ProfileCampus> options, String current) async {
    final c = await showModalBottomSheet<ProfileCampus>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          children: [
            Text('Choose a campus', style: AdmText.title()),
            const SizedBox(height: 8),
            for (final o in options)
              ListTile(
                leading: Icon(
                  o.key.startsWith('college')
                      ? Icons.account_balance_rounded
                      : Icons.school_rounded,
                  color: Adm.navy,
                ),
                title: Text(o.label),
                selected: o.key == current,
                onTap: () => Navigator.pop(context, o),
              ),
          ],
        ),
      ),
    );
    if (c != null && c.key != current) setState(() => _campus = c.key);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(campusProfileProvider(_campus));
    final page = async.value;
    return Scaffold(
      appBar: page == null ? AppBar(title: const Text('Campus profile')) : null,
      body: AsyncView<CampusProfilePage>(
        value: async,
        data: (p) => _Body(
          key: ValueKey(p.selected),
          page: p,
          onChoose: p.options.length > 1
              ? () => _choose(p.options, p.selected)
              : null,
        ),
        errorText: 'Could not load the campus profile.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(campusProfileProvider(_campus)),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({super.key, required this.page, this.onChoose});
  final CampusProfilePage page;
  final VoidCallback? onChoose;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  late CampusProfile? _p = widget.page.profile;
  late Map<String, String> _base = _initial;
  late final Map<String, TextEditingController> _c = {
    for (final e in _initial.entries)
      e.key: TextEditingController(text: e.value),
  };
  final Map<String, String> _picked = {};
  final Set<String> _removed = {};
  bool _busy = false;
  String? _note;
  Map<String, List<String>> _errors = {};

  Map<String, String> get _initial {
    final p = _p;
    if (p == null) return {};
    return {
      'name': p.name,
      if (p.isSchool) ...{
        'udise_code': p.udise ?? '',
        'affiliation_no': p.affiliation ?? '',
      } else ...{
        'aishe_code': p.aishe ?? '',
        if (!p.universityLocked) 'university_name': p.university ?? '',
      },
      'city_name': p.cityName ?? '',
      'address': p.address ?? '',
      'pincode': p.pincode ?? '',
      'email': p.email ?? '',
      'phone': p.phone ?? '',
      'website': p.website ?? '',
    };
  }

  bool get _edit => widget.page.canEdit;

  bool get _changed =>
      _picked.isNotEmpty ||
      _removed.isNotEmpty ||
      _base.entries.any((e) => _c[e.key]!.text.trim() != e.value.trim());

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _err(String key) => _errors[key]?.firstOrNull;

  void _touch() => setState(() => _note = null);

  Future<void> _pick(String field) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
    );
    if (x == null || !mounted) return;
    setState(() {
      _picked[field] = x.path;
      _removed.remove(field);
      _errors.remove(field);
      _note = null;
    });
  }

  void _removeImage(String field) => setState(() {
    _picked.remove(field);
    _removed.add(field);
    _note = null;
  });

  Future<void> _save() async {
    if (_busy) return;
    if (_c['name']!.text.trim().isEmpty) {
      setState(
        () => _errors = {
          'name': ['Please enter the campus name.'],
        },
      );
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
      _errors = {};
    });
    try {
      final res = await ref
          .read(campusProfileRepoProvider)
          .save(
            campus: widget.page.selected,
            fields: {for (final e in _c.entries) e.key: e.value.text.trim()},
            images: _picked,
            remove: _removed,
          );
      if (!mounted) return;
      showToast(context, res.message);
      setState(() {
        _picked.clear();
        _removed.clear();
        if (res.profile != null) _p = res.profile;
        // What is on screen is now what is saved.
        _base = {for (final e in _c.entries) e.key: e.value.text.trim()};
      });
      ref.invalidate(campusProfileProvider(widget.page.selected));
      ref.invalidate(campusProfileProvider(''));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = e.errors;
        _note = e.errors.values.firstOrNull?.firstOrNull ?? e.friendly;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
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
    if (discard == true && mounted) navigator.pop();
  }

  Widget _input(
    String key,
    String label, {
    TextInputType? keyboard,
    int lines = 1,
    TextCapitalization caps = TextCapitalization.none,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: AdmInput(
      label: label,
      controller: _c[key]!,
      enabled: _edit && !_busy,
      keyboard: keyboard,
      lines: lines,
      capitalization: caps,
      errorText: _err(key),
      action: lines > 1 ? TextInputAction.newline : TextInputAction.next,
      onChanged: (_) => _touch(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return PopScope(
      canPop: !_changed || _busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: _edit && p != null
            ? AdmBottomBar(
                note: _note,
                child: AdmButton(
                  label: 'Save campus profile',
                  busy: _busy,
                  onPressed: _changed ? _save : null,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: 'Campus profile',
              subtitle: p == null
                  ? 'No campus'
                  : widget.page.options
                            .where((o) => o.key == widget.page.selected)
                            .map((o) => o.label)
                            .firstOrNull ??
                        p.name,
              actions: [
                if (widget.onChoose != null)
                  IconButton(
                    tooltip: 'Change campus',
                    icon: const Icon(Icons.swap_horiz_rounded),
                    onPressed: widget.onChoose,
                  ),
              ],
              bottom: 14,
            ),
            Expanded(
              child: p == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          widget.page.options.isEmpty
                              ? 'No school or college is linked to this login.'
                              : 'Choose your school or college first.',
                          textAlign: TextAlign.center,
                          style: AdmText.body(),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        if (!_edit)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              'Your role can see this page but not change it.',
                              style: AdmText.small(),
                            ),
                          ),
                        _input('name', 'Name', caps: TextCapitalization.words),
                        AdmPanel(
                          divided: true,
                          children: [
                            AdmDetail(
                              icon: Icons.pin_rounded,
                              label: 'Code',
                              value: (p.code ?? '').isEmpty ? '—' : p.code!,
                            ),
                            if (p.isSchool)
                              AdmDetail(
                                icon: Icons.menu_book_rounded,
                                label: 'Boards',
                                value: p.boards.isEmpty
                                    ? '—'
                                    : p.boards.join(', '),
                              ),
                            AdmDetail(
                              icon: Icons.map_rounded,
                              label: 'State',
                              value: (p.state ?? '').isEmpty ? '—' : p.state!,
                            ),
                            AdmDetail(
                              icon: Icons.location_city_rounded,
                              label: 'City',
                              value: (p.city ?? '').isEmpty ? '—' : p.city!,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (p.isSchool) ...[
                          _input('udise_code', 'UDISE'),
                          _input('affiliation_no', 'Affiliation number'),
                        ] else ...[
                          _input('aishe_code', 'AISHE'),
                          if (p.universityLocked)
                            AdmPanel(
                              children: [
                                AdmDetail(
                                  icon: Icons.account_balance_rounded,
                                  label: 'University',
                                  value: p.university ?? '—',
                                ),
                              ],
                            )
                          else
                            _input('university_name', 'University'),
                          if (p.universityLocked) const SizedBox(height: 14),
                        ],
                        _input('city_name', 'City label'),
                        _input(
                          'address',
                          'Address',
                          lines: 2,
                          caps: TextCapitalization.sentences,
                        ),
                        _input(
                          'pincode',
                          'Pincode',
                          keyboard: TextInputType.number,
                        ),
                        _input(
                          'email',
                          'Email',
                          keyboard: TextInputType.emailAddress,
                        ),
                        _input('phone', 'Phone', keyboard: TextInputType.phone),
                        _input(
                          'website',
                          'Website',
                          keyboard: TextInputType.url,
                        ),
                        const AdmHeading('Certificate — right side'),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'These three images print on the right of student, '
                            'teacher and HOD certificates of this campus.',
                            style: AdmText.small(),
                          ),
                        ),
                        AdmPanel(
                          divided: true,
                          children: [for (final b in p.brands) _brand(b)],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _brand(BrandImage b) {
    final path = _picked[b.field];
    final gone = _removed.contains(b.field);
    final has = path != null || (!gone && b.url != null);
    final Widget preview = path != null
        ? Image.file(File(path), fit: BoxFit.contain)
        : (!gone && b.url != null)
        ? NetImage(
            b.url,
            fit: BoxFit.contain,
            fallback: const Icon(Icons.image_rounded, color: Adm.muted),
          )
        : const Icon(Icons.image_outlined, color: Adm.muted);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Adm.tile,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(child: preview),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.label, style: AdmText.strong()),
                    const SizedBox(height: 2),
                    Text(
                      path != null
                          ? 'New image — saved when you save'
                          : gone
                          ? 'Will be removed when you save'
                          : has
                          ? 'Image added'
                          : 'No image yet',
                      style: AdmText.small(),
                    ),
                    if (_edit)
                      Wrap(
                        spacing: 4,
                        children: [
                          TextButton(
                            onPressed: _busy ? null : () => _pick(b.field),
                            child: Text(has ? 'Change' : 'Add'),
                          ),
                          if (has)
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _removeImage(b.field),
                              style: TextButton.styleFrom(
                                foregroundColor: Adm.bad,
                              ),
                              child: const Text('Remove'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (_err(b.field) != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_err(b.field)!, style: AdmText.small(Adm.bad)),
            ),
        ],
      ),
    );
  }
}
