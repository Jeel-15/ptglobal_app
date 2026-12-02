// The signed-in person: students stay simple, staff carry what they may do.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/session/auth_models.dart';

void main() {
  test('a student has no staff access', () {
    final u = AuthUser.fromJson({'id': 1, 'name': 'A', 'is_student': true});
    expect(u.isStudent, isTrue);
    expect(u.isStaff, isFalse);
    expect(u.can('student.view'), isFalse);
    expect(u.schoolIds, isEmpty);
  });

  test('a staff member keeps permissions and campus through a save', () {
    final u = AuthUser.fromJson({
      'id': 2,
      'name': 'Principal',
      'is_student': false,
      'is_educator': true,
      'permissions': ['student.view', 'student.approve'],
      'campus': {
        'school_ids': [3, '4'],
        'college_ids': [],
      },
    });
    expect(u.isStaff, isTrue);
    expect(u.isEducator, isTrue);
    expect(u.can('student.approve'), isTrue);
    expect(u.can('staff.add'), isFalse);
    expect(u.schoolIds, [3, 4]);
    final back = AuthUser.fromJson(u.toJson());
    expect(back.permissions, u.permissions);
    expect(back.schoolIds, [3, 4]);
  });
}
