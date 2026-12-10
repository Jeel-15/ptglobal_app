import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'master_list_screen.dart';
import 'masters_data.dart';

/// The website's Masters menu for the app, view only: the school, college,
/// location, question and shared lists this login may see. Adding, changing,
/// deleting and importing stay on the website.
class MastersScreen extends ConsumerWidget {
  const MastersScreen({super.key});

  static const _groups = [
    'School',
    'College',
    'Location',
    'Question',
    'Shared',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mastersCatalogueProvider);
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Masters')) : null,
      body: AsyncView<List<Map<String, dynamic>>>(
        value: async,
        data: (List<Map<String, dynamic>> list) => RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top,
          onRefresh: () async {
            ref.invalidate(mastersCatalogueProvider);
            await ref.read(mastersCatalogueProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              AdmHero(
                title: 'Masters',
                subtitle: list.length == 1
                    ? '1 list to view'
                    : '${list.length} lists to view',
                bottom: 14,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Lists are for viewing here. Add, change, delete and import are on the website.',
                        style: AdmText.small(),
                      ),
                    ),
                    for (final g in _groups)
                      if (list.any((m) => m['group'] == g)) ...[
                        AdmHeading(g),
                        AdmPanel(
                          children: [
                            for (final m in list.where((m) => m['group'] == g))
                              AdmRow(
                                leading: const AdmIconTile(
                                  Icons.list_alt_rounded,
                                ),
                                title: '${m['label']}',
                                onTap: () => Navigator.of(context).push<void>(
                                  MaterialPageRoute(
                                    builder: (_) => MasterListScreen(
                                      keyName: '${m['key']}',
                                      label: '${m['label']}',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
        errorText: 'Could not load the masters.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(mastersCatalogueProvider),
      ),
    );
  }
}
