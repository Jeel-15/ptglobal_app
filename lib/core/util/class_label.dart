/// The server names a class "6"; the app says "Class 6" wherever it shows one,
/// so the same class never reads two ways.
String classLabel(String v) {
  final t = v.trim();
  return RegExp(r'^\d+$').hasMatch(t) ? 'Class $t' : v;
}

/// "6, 7" (the website's short list) as "Class 6, Class 7".
String classLabels(String joined) =>
    joined.split(',').map((e) => classLabel(e.trim())).join(', ');
