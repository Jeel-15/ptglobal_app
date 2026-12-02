import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';

void main() {
  test('certificate is available by default (current API omits the flag)', () {
    final c = CertItem.fromJson({'uuid': 'u', 'title': 'T'});
    expect(c.available, true);
  });

  test('available:false marks a pending certificate (web parity)', () {
    final c = CertItem.fromJson({
      'uuid': 'u',
      'title': 'T',
      'available': false,
    });
    expect(c.available, false);
  });
}
