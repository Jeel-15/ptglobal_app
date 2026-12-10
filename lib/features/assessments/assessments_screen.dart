import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/paged.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import 'assessment_detail_screen.dart';
import 'assessment_models.dart';
import '../../core/util/plural.dart';

/// The website's Assessments page: those for the student's board, grade and
/// medium, with the Type and Subject filters.
class AssessmentsScreen extends ConsumerStatefulWidget {
  const AssessmentsScreen({super.key});

  @override
  ConsumerState<AssessmentsScreen> createState() => _AssessmentsState();
}

class _AssessmentsState extends ConsumerState<AssessmentsScreen> {
  late final Paged<AssessmentItem> _paged;
  String? _type;
  int? _subject;

  @override
  void initState() {
    super.initState();
    _paged = Paged<AssessmentItem>((page) async {
      final r = await ref
          .read(apiProvider)
          .get(
            '/assessments',
            query: {'page': page, 'type': ?_type, 'subject_id': ?_subject},
          );
      return PageResult(
        [
          for (final j in asMapList(r.data['assessments']))
            AssessmentItem.fromJson(j),
        ],
        asInt((r.meta ?? const {})['last_page']) ?? 1,
        {
          'types': asMapList(r.data['types']),
          'subjects': asMapList(r.data['subjects']),
        },
      );
    })..reset();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  Widget _filter<T>(
    String all,
    T? value,
    List<(T, String)> options,
    void Function(T?) pick,
  ) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Ptg.line, width: 1.5),
      ),
      child: DropdownButton<T?>(
        value: value,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        style: PtgText.body(14, weight: 800, color: Ptg.navy),
        items: [
          DropdownMenuItem<T?>(value: null, child: Text(all)),
          for (final o in options)
            DropdownMenuItem<T?>(
              value: o.$1,
              child: Text(o.$2, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          pick(v);
          _paged.reset();
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final note = PtgText.body(13.5, color: Ptg.muted, weight: 700);
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text('Assessments', style: PtgText.display(22, weight: 700)),
      ),
      body: ListenableBuilder(
        listenable: _paged,
        builder: (context, _) {
          final types = asMapList(_paged.extra['types']);
          final subjects = asMapList(_paged.extra['subjects']);
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        _filter<String>('All types', _type, [
                          for (final t in types)
                            (asStr(t['code']) ?? '', asStr(t['name']) ?? ''),
                        ], (v) => _type = v),
                        const SizedBox(width: 10),
                        _filter<int>('All subjects', _subject, [
                          for (final s in subjects)
                            (asInt(s['id']) ?? 0, asStr(s['name']) ?? ''),
                        ], (v) => _subject = v),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Showing assessments for your board, grade and medium.',
                      style: note,
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  itemCount: _paged.items.length,
                  itemBuilder: (context, i) => _card(_paged.items[i], note),
                ),
              ),
              PagedFooter(
                paged: _paged,
                emptyTitle: 'No assessments yet',
                emptyBody:
                    'No published assessment matches your board and grade yet. Check back soon.',
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          );
        },
      ),
    );
  }

  Widget _card(AssessmentItem a, TextStyle note) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () => Navigator.of(context).push(
          FadeUpRoute(builder: (_) => AssessmentDetailScreen(uuid: a.uuid)),
        ),
        scale: .98,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Ptg.line, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                a.type,
                style: PtgText.body(12.5, weight: 900, color: Ptg.tealDark),
              ),
              const SizedBox(height: 4),
              Text(a.title, style: PtgText.display(18, weight: 700)),
              if (a.scope != null) Text(a.scope!, style: note),
              const SizedBox(height: 6),
              Text(
                '${plural(a.questions, 'question')} · ${a.duration}',
                style: PtgText.body(13.5, weight: 800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
