import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';

/// The website's online reader: read inside the app, no copy left to download.
/// The file lives in the app's private cache only while the book is open.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.slug, required this.title});
  final String slug;
  final String title;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<ReaderScreen> {
  PdfControllerPinch? _controller;
  File? _file;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _delete(_file);
    super.dispose();
  }

  void _delete(File? file) {
    try {
      file?.deleteSync();
    } catch (_) {
      // The system clears the cache folder anyway.
    }
  }

  Future<void> _open() async {
    setState(() => _error = null);
    final api = ref.read(apiProvider);
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/reading-${DateTime.now().microsecondsSinceEpoch}.pdf',
      );
      await api.download('/books/${widget.slug}/file', file.path);
      if (!mounted) {
        _delete(file);
        return;
      }
      setState(() {
        _file = file;
        _controller = PdfControllerPinch(
          document: PdfDocument.openFile(file.path),
        );
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = ApiException(
            kind: ApiErrorKind.unknown,
            message: 'Could not open this book.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      title: Text(widget.title, style: PtgText.display(18, weight: 700)),
    ),
    body: _error != null
        ? StateMessage.error(_error!, onRetry: _open)
        : _controller == null
        ? const Center(child: CircularProgressIndicator(color: Ptg.teal))
        : PdfViewPinch(controller: _controller!),
  );
}
