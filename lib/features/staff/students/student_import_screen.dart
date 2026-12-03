import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'students_data.dart';

/// Import students from a CSV file, as the website's "Import CSV" does:
/// take the sample, fill it, upload it, read what happened.
class StudentImportScreen extends ConsumerStatefulWidget {
  const StudentImportScreen({super.key});

  @override
  ConsumerState<StudentImportScreen> createState() => _ImportState();
}

class _ImportState extends ConsumerState<StudentImportScreen> {
  static const _maxBytes = 5 * 1024 * 1024;

  (String path, String name)? _file;
  ImportResult? _result;
  String? _error;
  bool _busy = false;

  Future<void> _choose() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
    if (picked.isEmpty || !mounted) return;
    final f = picked.first;
    final path = f.path;
    if (path == null) return;
    final size = await File(path).length();
    if (!mounted) return;
    setState(() {
      _result = null;
      _file = size > _maxBytes ? null : (path, f.name);
      _error = size > _maxBytes ? 'The file is larger than 5 MB.' : null;
    });
  }

  Future<void> _upload() async {
    final file = _file;
    if (file == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(studentsRepoProvider).import(file.$1, file.$2);
      if (!mounted) return;
      setState(() {
        _result = r;
        // A file is sent once; pick again to send another.
        _file = null;
        _busy = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.firstError('csv_file') ?? e.friendly;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(studentFormOptionsProvider).value;
    final sample = options?.sampleUrl;
    return Scaffold(
      bottomNavigationBar: AdmBottomBar(
        note: _error,
        child: AdmButton(
          label: 'Import',
          icon: Icons.upload_rounded,
          busy: _busy,
          onPressed: _file == null ? null : _upload,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const AdmHero(
            title: 'Import students',
            subtitle: 'Add many students at once',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdmHeading('Step 1 · Fill the sample file'),
                AdmPanel(
                  children: [
                    AdmRow(
                      icon: Icons.table_view_rounded,
                      title: 'Sample CSV',
                      subtitle: 'Keep the first line (column names) as it is.',
                      chevron: Icons.download_rounded,
                      onTap: sample == null
                          ? null
                          : () => launchUrl(
                              Uri.parse(sample),
                              mode: LaunchMode.externalApplication,
                            ),
                    ),
                  ],
                ),
                const AdmHeading('Step 2 · Choose your file'),
                _drop(),
                if (_result != null) ..._report(_result!),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The big place to tap for the file.
  Widget _drop() {
    final chosen = _file != null;
    return AdmPanel(
      children: [
        InkWell(
          onTap: _busy ? null : _choose,
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: chosen ? Adm.okTint : Adm.bg,
              borderRadius: BorderRadius.circular(Adm.radiusSmall),
              border: Border.all(
                color: chosen ? Adm.ok : Adm.lineStrong,
                width: 1.4,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  chosen ? Icons.check_rounded : Icons.cloud_upload_rounded,
                  size: 40,
                  color: chosen ? Adm.ok : Adm.navy,
                ),
                const SizedBox(height: 10),
                Text(
                  _file?.$2 ?? 'Choose a CSV file',
                  textAlign: TextAlign.center,
                  style: AdmText.strong(),
                ),
                Text(
                  chosen ? 'Tap to choose another' : 'CSV only, up to 5 MB',
                  style: AdmText.small(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _report(ImportResult r) => [
    const AdmHeading('Result'),
    Semantics(
      liveRegion: true,
      child: Row(
        children: [
          _total('Added', r.added, AdmTone.ok),
          const SizedBox(width: 10),
          _total('Updated', r.updated, AdmTone.info),
          const SizedBox(width: 10),
          _total('Skipped', r.skipped, AdmTone.bad),
        ],
      ),
    ),
    if (r.skips.isNotEmpty) ...[
      const AdmHeading('Skipped lines'),
      AdmPanel(
        divided: true,
        children: [
          for (final line in r.skips)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(line, style: AdmText.small(Adm.ink)),
            ),
        ],
      ),
      if (r.skipped > r.skips.length)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'And ${r.skipped - r.skips.length} more.',
            style: AdmText.small(),
          ),
        ),
    ],
  ];

  Widget _total(String word, int n, AdmTone tone) {
    final (bg, fg) = AdmBadge.colors(tone);
    return Expanded(
      child: MergeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(Adm.radius),
          ),
          child: Column(
            children: [
              AdmCount(n, style: AdmText.figure(fg)),
              Text(word, style: AdmText.label(fg)),
            ],
          ),
        ),
      ),
    );
  }
}
