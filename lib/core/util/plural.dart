/// "1 question", "2 questions": the number, then the word in the right form.
/// A value of exactly one (also "1" or "1.0") takes the singular.
String plural(Object? n, String one, [String? many]) {
  final v = n is num ? n : num.tryParse('${n ?? 0}') ?? 0;
  return '${n ?? 0} ${v == 1 ? one : (many ?? '${one}s')}';
}
