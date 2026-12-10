// Staff are shown the legal and about pages, not the student contest pages.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/profile/help_section.dart';

void main() {
  test('staff links leave out the student contest pages', () {
    final staff = HelpSection.staffLinks.map((l) => l.$2).toList();
    expect(staff, contains('Privacy policy'));
    expect(staff, contains('Terms & conditions'));
    expect(staff, isNot(contains('Country profiles')));
    expect(staff, isNot(contains('Kalakriti')));
    // Students still have all of them.
    expect(HelpSection.links.map((l) => l.$2), contains('Kalakriti'));
  });
}
