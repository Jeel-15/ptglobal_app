import 'package:intl/intl.dart';

/// "2026-12-26" or ISO timestamps -> "26 Dec 2026". Unparseable text (the CMS
/// sometimes holds free text such as "JAN 2027 FOR STUDENTS") passes through.
String? prettyDate(String? v) {
  if (v == null || v.trim().isEmpty) return null;
  final d = DateTime.tryParse(v.trim());
  return d == null ? v : DateFormat('d MMM y').format(d.toLocal());
}
