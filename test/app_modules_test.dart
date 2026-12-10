// The phone app shows the work of school and college roles only. Contests and
// the website's own management pages stay on the website, even when a role
// somehow holds their permissions.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/session/auth_models.dart';
import 'package:ptglobal_app/features/staff/campuses/campus_detail_screen.dart';
import 'package:ptglobal_app/features/staff/campuses/campuses_screen.dart';
import 'package:ptglobal_app/features/staff/console_modules.dart';

void main() {
  test('Super Admin work is never shown, whatever the permissions say', () {
    final everything = AuthUser(
      id: 1,
      name: 'All',
      permissions: {
        for (final m in consoleModules) m.permission,
        for (final m in consoleModules) ...m.orPermissions,
      },
    );
    expect(permittedModules(everything).length, consoleModules.length);
    expect(modulesFor(everything).map((m) => m.id).toSet(), appModuleIds);
    for (final hidden in [
      'Contests',
      'Question bank',
      'Blog posts',
      'Events',
      'Books',
      'Masters',
      'Assessments',
      'Email templates',
      'Testimonials',
      'Page heroes',
      'Contact inquiries',
      'Art inquiries',
    ]) {
      expect(modulesFor(everything).map((m) => m.id), isNot(contains(hidden)));
    }
  });

  test('a role sees only the kept pages its permissions open', () {
    const teacher = AuthUser(
      id: 2,
      name: 'T',
      permissions: {'dashboard.view', 'contest.view', 'subject.view'},
    );
    expect(modulesFor(teacher), isEmpty);
    const principal = AuthUser(
      id: 3,
      name: 'P',
      permissions: {'student.view', 'staff.view', 'campus_profile.view'},
    );
    expect(modulesFor(principal).map((m) => m.id), [
      'Students',
      'Staff',
      'Campus profile',
    ]);
  });

  test(
    'a college person is not shown Schools, a school person not Colleges',
    () {
      const both = {'school.view', 'college.view'};
      const college = AuthUser(
        id: 4,
        name: 'C',
        permissions: both,
        collegeIds: [2],
      );
      const school = AuthUser(
        id: 5,
        name: 'S',
        permissions: both,
        schoolIds: [1],
      );
      const unknown = AuthUser(id: 6, name: 'U', permissions: both);
      expect(modulesFor(college).map((m) => m.id), ['Colleges']);
      expect(modulesFor(school).map((m) => m.id), ['Schools']);
      expect(modulesFor(unknown).map((m) => m.id), ['Schools', 'Colleges']);
    },
  );

  test('the menu line says only what the role can do', () {
    ConsoleModule m(String id) => consoleModules.firstWhere((x) => x.id == id);
    const viewer = AuthUser(id: 7, name: 'V', permissions: {'student.view'});
    const admin = AuthUser(
      id: 8,
      name: 'A',
      permissions: {
        'student.view',
        'student.add',
        'student.approve',
        'student.import',
      },
    );
    expect(m('Students').subtitleFor(viewer), 'See your students');
    expect(
      m('Students').subtitleFor(admin),
      'Add, approve and import students',
    );
    expect(
      m('Campus profile').subtitleFor(admin),
      m('Campus profile').subtitle,
    );
  });

  test('one campus opens its page, several open the list', () {
    const one = AuthUser(id: 1, name: 'A', schoolIds: [4]);
    const two = AuthUser(id: 2, name: 'B', schoolIds: [4, 5]);
    const none = AuthUser(id: 3, name: 'C');
    expect(campusPage('school', one), isA<CampusDetailScreen>());
    expect(campusPage('school', two), isA<CampusesScreen>());
    expect(campusPage('school', none), isA<CampusesScreen>());
    expect(campusPage('college', one), isA<CampusesScreen>());
  });
}
