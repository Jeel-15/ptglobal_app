import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'network/api_exception.dart';
import 'providers.dart';

/// Downloads an authenticated API file (certificate PDF, brochure, essay
/// form, reading material) to the app's temp folder and opens it with the
/// device viewer. Returns an error message, or null on success.
Future<String?> openApiFile(
  WidgetRef ref,
  String apiPath,
  String fileName,
) async {
  try {
    final dir = await getTemporaryDirectory();
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '${dir.path}/$safe';
    await ref.read(apiProvider).download(apiPath, path);
    final r = await OpenFilex.open(path);
    if (r.type != ResultType.done) {
      return 'No app found to open this file. Install a PDF viewer.';
    }
    return null;
  } on ApiException catch (e) {
    return e.friendly;
  } catch (_) {
    return 'Could not open the file.';
  }
}
