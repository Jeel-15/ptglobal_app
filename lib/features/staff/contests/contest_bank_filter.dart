import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';

/// One filter of the website's question bank: the parameter it sends, the list
/// it picks from, and the filters that must be chosen above it.
class _Field {
  const _Field(
    this.param,
    this.label,
    this.list, {
    this.track,
    this.clears = const [],
  });
  final String param;
  final String label;
  final String list;

  /// Shown only for this track ('school' or 'college'); null = always.
  final String? track;

  /// Chosen values that are dropped when this one changes.
  final List<String> clears;
}

const _fields = [
  _Field('type', 'Question type', 'types'),
  _Field('academic_track', 'School or college', 'tracks'),
  _Field(
    'country_id',
    'Country',
    'countries',
    clears: [
      'board_id',
      'medium_id',
      'grade_id',
      'subject_id',
      'university_id',
      'degree_level_id',
      'degree_id',
      'major_id',
      'semester_id',
    ],
  ),
  _Field(
    'board_id',
    'Board',
    'boards',
    track: 'school',
    clears: ['medium_id', 'grade_id', 'subject_id'],
  ),
  _Field(
    'medium_id',
    'Medium',
    'mediums',
    track: 'school',
    clears: ['grade_id', 'subject_id'],
  ),
  _Field(
    'grade_id',
    'Class',
    'grades',
    track: 'school',
    clears: ['subject_id'],
  ),
  _Field('subject_id', 'Subject', 'subjects', track: 'school'),
  _Field(
    'university_id',
    'University',
    'universities',
    track: 'college',
    clears: ['degree_level_id', 'degree_id', 'major_id', 'semester_id'],
  ),
  _Field(
    'degree_level_id',
    'Degree level',
    'degree_levels',
    track: 'college',
    clears: ['degree_id', 'major_id'],
  ),
  _Field(
    'degree_id',
    'Degree',
    'degrees',
    track: 'college',
    clears: ['major_id'],
  ),
  _Field(
    'major_id',
    'Major',
    'majors',
    track: 'college',
    clears: ['semester_id'],
  ),
  _Field('semester_id', 'Semester', 'semesters', track: 'college'),
  _Field('bloom_level_id', 'Bloom level', 'bloom_levels'),
  _Field('difficulty_band_id', 'Difficulty', 'difficulty_bands'),
];

/// What is filtered, as `{param: (value, name)}`.
typedef BankFilters = Map<String, ({Object value, String name})>;

/// The filters of the website's contest question bank, in a sheet: each list
/// follows what is chosen above it, like the website.
class BankFilterSheet extends ConsumerStatefulWidget {
  const BankFilterSheet({
    super.key,
    required this.contestId,
    required this.current,
  });
  final int contestId;
  final BankFilters current;

  @override
  ConsumerState<BankFilterSheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<BankFilterSheet> {
  late final BankFilters _chosen = {...widget.current};
  Map<String, dynamic> _lists = {};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final lists = await ref.read(contestsRepoProvider).bankFilterOptions(
        widget.contestId,
        {for (final e in _chosen.entries) e.key: e.value.value},
      );
      if (mounted) setState(() => _lists = lists);
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<({Object id, String name})> _options(_Field f) => [
    for (final j in asMapList(_lists[f.list]))
      if (j['id'] != null)
        (id: j['id']! as Object, name: asStr(j['name']) ?? '${j['id']}'),
  ];

  /// A list can be opened once it has choices (or holds one to change).
  bool _open(_Field f) =>
      _options(f).isNotEmpty || _chosen.containsKey(f.param);

  bool _shown(_Field f) {
    final track = _chosen['academic_track']?.value;
    return f.track == null ||
        track == null ||
        track == 'both' ||
        track == f.track;
  }

  Future<void> _pick(_Field f) async {
    final opts = _options(f);
    final picked = await showModalBottomSheet<({Object id, String name})?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ChoiceSheet(
        title: f.label,
        options: opts,
        selected: _chosen[f.param]?.value,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.id == '') {
        _chosen.remove(f.param);
      } else {
        _chosen[f.param] = (value: picked.id, name: picked.name);
      }
      for (final k in f.clears) {
        _chosen.remove(k);
      }
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text('Filter questions', style: AdmText.title()),
                ),
                TextButton(
                  onPressed: _chosen.isEmpty
                      ? null
                      : () => Navigator.pop(
                          context,
                          <String, ({Object value, String name})>{},
                        ),
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
          Flexible(
            child: _failed
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: TextButton(
                      onPressed: _load,
                      child: const Text(
                        'Could not load the lists. Tap to retry.',
                      ),
                    ),
                  )
                : ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    children: [
                      if (_loading) const LinearProgressIndicator(minHeight: 2),
                      for (final f in _fields)
                        if (_shown(f))
                          AdmSelect(
                            label: f.label,
                            value:
                                _chosen[f.param]?.name ??
                                (_open(f) ? 'Any' : null),
                            waiting: 'Choose the field above first',
                            onTap: _open(f) ? () => _pick(f) : null,
                          ),
                    ],
                  ),
          ),
          AdmBottomBar(
            child: AdmButton(
              label: 'Show questions',
              onPressed: () => Navigator.pop(context, _chosen),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A plain list of choices with "Any" on top.
class _ChoiceSheet extends StatefulWidget {
  const _ChoiceSheet({
    required this.title,
    required this.options,
    required this.selected,
  });
  final String title;
  final List<({Object id, String name})> options;
  final Object? selected;

  @override
  State<_ChoiceSheet> createState() => _ChoiceState();
}

class _ChoiceState extends State<_ChoiceSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final o in widget.options)
        if (o.name.toLowerCase().contains(_q.toLowerCase())) o,
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.title, style: AdmText.title()),
              ),
            ),
            if (widget.options.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    prefixIcon: Icon(Icons.search_rounded, size: 21),
                  ),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    title: const Text('Any'),
                    selected: widget.selected == null,
                    onTap: () =>
                        Navigator.pop(context, (id: '' as Object, name: '')),
                  ),
                  for (final o in shown)
                    ListTile(
                      title: Text(o.name),
                      selected: widget.selected == o.id,
                      trailing: widget.selected == o.id
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.pop(context, o),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
