import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/files.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../certificates/certificate_screen.dart';
import 'own_result.dart';

/// S7 - upload contests (art / essay entries). One entry per student; the
/// server enforces size, type and PDF page limits and there is no student
/// replace (rule A.70), so the panel shows the limits before picking.
class SubmissionPanel extends ConsumerStatefulWidget {
  const SubmissionPanel({super.key, required this.contestUuid, this.onChanged});
  final String contestUuid;
  final VoidCallback? onChanged;

  @override
  ConsumerState<SubmissionPanel> createState() => _SubmissionPanelState();
}

class _SubmissionPanelState extends ConsumerState<SubmissionPanel> {
  Map<String, dynamic>? _d;
  ApiException? _error;
  bool _loading = true;
  bool _uploading = false;
  String? _msg;

  String get _base => '/contests/${widget.contestUuid}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ref.read(apiProvider).get('$_base/submission');
      if (!mounted) return;
      setState(() {
        _d = r.data;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _pick() async {
    final limits = asMap(_d?['limits']);
    final maxBytes = asInt(limits['max_bytes']);
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (picked.isEmpty) return;
    final file = picked.first;
    final path = file.path;
    if (path == null) return;
    final size = await File(path).length();
    if (maxBytes != null && size > maxBytes) {
      setState(
        () => _msg =
            asStr(limits['too_large']) ??
            'File is too large (max ${asStr(limits['size_label']) ?? '$maxBytes bytes'}).',
      );
      return;
    }
    // One entry only and it cannot be replaced, so picking is not submitting.
    if (!mounted || !await confirmEntry(context, file.name, size)) return;
    setState(() {
      _uploading = true;
      _msg = null;
    });
    try {
      final r = await ref
          .read(apiProvider)
          .upload(
            '$_base/submissions',
            field: 'file',
            filePath: path,
            fileName: file.name,
          );
      Haptics.success();
      _msg = asStr(r.data['message']) ?? 'Entry submitted.';
      await _load();
      widget.onChanged?.call();
    } on ApiException catch (e) {
      Haptics.error();
      _msg = e.firstError('file') ?? e.friendly;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator(color: Ptg.teal)),
      );
    }
    if (_error != null || _d == null) {
      return Text(
        _error?.friendly ?? 'Could not load your entry.',
        style: PtgText.body(14, color: Ptg.muted, weight: 700),
      );
    }
    final d = _d!;
    final sub = asMap(d['submission']);
    final limits = asMap(d['limits']);
    final canUpload = asBool(d['can_upload']);
    String? when;
    final at = asStr(sub['submitted_at']);
    final dt = at == null ? null : DateTime.tryParse(at);
    if (dt != null) when = DateFormat('d MMM y, h:mm a').format(dt.toLocal());
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Ptg.line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your entry', style: PtgText.display(19, weight: 700)),
          const SizedBox(height: 8),
          if (sub.isNotEmpty) ...[
            _row('Entry code', asStr(sub['entry_code'])),
            _row('File', asStr(sub['original_name'])),
            _row(
              'Status',
              (asStr(sub['status_label']) ?? '')
                  .replaceAll('_', ' ')
                  .replaceFirstMapped(
                    RegExp(r'^.'),
                    (m) => m[0]!.toUpperCase(),
                  ),
            ),
            _row('Submitted', when),
            if (asBool(sub['is_winner']))
              _row('Result', 'Winner #${asInt(sub['winner_rank']) ?? ''}'),
            if (asBool(d['reference_available'])) ...[
              const SizedBox(height: 12),
              ChunkyButton.secondary(
                label: 'Download reference',
                icon: Icons.download_rounded,
                height: 46,
                onPressed: () async {
                  final e = await openApiFile(
                    ref,
                    '$_base/submission/reference',
                    'reference-${widget.contestUuid}.pdf',
                  );
                  if (e != null && mounted) setState(() => _msg = e);
                },
              ),
            ],
            const SizedBox(height: 12),
            ChunkyButton.secondary(
              label: 'View my file',
              icon: Icons.visibility_rounded,
              height: 46,
              onPressed: () async {
                final e = await openApiFile(
                  ref,
                  '$_base/submission/file',
                  asStr(sub['original_name']) ?? 'entry',
                );
                if (e != null && mounted) setState(() => _msg = e);
              },
            ),
          ] else ...[
            Text(
              canUpload
                  ? 'Upload your entry (${asStr(limits['types_label']) ?? 'PDF or image'}, max ${asStr(limits['size_label']) ?? 'size set by organiser'}). Only one entry is allowed and it cannot be replaced.'
                  : asBool(d['needs_payment'])
                  ? 'Complete payment to unlock upload.'
                  : !asBool(d['registration_confirmed'])
                  ? 'Register for this contest to submit an entry.'
                  : !asBool(d['contest_live'])
                  ? 'Uploads open when the contest goes live.'
                  : 'Uploads are closed.',
              style: PtgText.body(14, color: Ptg.muted, weight: 700),
            ),
            if (canUpload) ...[
              const SizedBox(height: 14),
              ChunkyButton(
                label: 'Choose file & submit',
                icon: Icons.upload_file_rounded,
                height: 50,
                loading: _uploading,
                onPressed: _pick,
              ),
            ],
          ],
          OwnResult(
            data: d,
            onCertificate: (uuid) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CertificateScreen(uuid: uuid),
              ),
            ),
          ),
          if (_msg != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _msg!,
                style: PtgText.body(13.5, color: Ptg.tealDark, weight: 800),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(String l, String? v) => v == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  l,
                  style: PtgText.body(13, color: Ptg.muted, weight: 800),
                ),
              ),
              Expanded(child: Text(v, style: PtgText.body(14.5, weight: 800))),
            ],
          ),
        );
}

/// "Submit this file?" with its name and size. True when the student agrees.
Future<bool> confirmEntry(BuildContext context, String name, int bytes) async {
  final size = bytes < 1024 * 1024
      ? '${(bytes / 1024).ceil()} KB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Submit this file?', style: PtgText.display(22)),
      content: Text(
        '$name\n$size\n\nYou can submit only once. The file cannot be '
        'replaced afterwards.',
        style: PtgText.body(15, color: Ptg.muted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text('Cancel', style: PtgText.body(15, weight: 800)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(
            'Submit',
            style: PtgText.body(15, weight: 800, color: Ptg.tealDark),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
