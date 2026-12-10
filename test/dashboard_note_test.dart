// The "Today: ..." line is left out when it only repeats the campus name.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/staff/staff_data.dart';

StaffDashboard _d(String title, String note) =>
    StaffDashboard(scopeTitle: title, scopeNote: note);

void main() {
  test('note that only repeats the campus name is dropped', () {
    expect(
      _d('School overview · QA Beta School', 'QA Beta School.').repeatsTitle,
      isTrue,
    );
    expect(_d('QA Beta School', 'QA Beta School.').repeatsTitle, isTrue);
  });

  test('a note with real information stays', () {
    expect(
      _d(
        'Teacher overview · QA Beta School',
        'your students’ contest activity.',
      ).repeatsTitle,
      isFalse,
    );
    expect(_d('Overview', '').repeatsTitle, isFalse);
  });
}
