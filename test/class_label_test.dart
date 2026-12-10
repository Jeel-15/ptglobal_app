// A class is "Class 6" everywhere in the staff app, never a bare "6" in one
// place and "Class 6" in another.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/util/class_label.dart';
import 'package:ptglobal_app/features/staff/staff/staff_data.dart';

void main() {
  test('a number becomes Class N, a name stays', () {
    expect(classLabel('6'), 'Class 6');
    expect(classLabel('NURSERY'), 'NURSERY');
    expect(classLabel('Class 7'), 'Class 7');
    expect(classLabels('6, 7'), 'Class 6, Class 7');
    expect(classLabels(''), '');
  });

  test('the staff list says Class for a school teacher, not for a college', () {
    final school = StaffRow.fromJson({
      'id': 1,
      'type': 'school',
      'name': 'A',
      'teaching': '6, 7',
    });
    final college = StaffRow.fromJson({
      'id': 2,
      'type': 'college',
      'name': 'B',
      'teaching': '1, 2',
    });
    expect(school.teaching, 'Class 6, Class 7');
    expect(college.teaching, '1, 2');
  });
}
