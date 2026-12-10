// The admin console's Students page on the phone: only for a role that has it,
// tabs with counts, filters, search, the profile, and only the allowed buttons.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/app_config.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/session/auth_models.dart';
import 'package:ptglobal_app/features/staff/console_modules.dart';
import 'package:ptglobal_app/features/staff/staff_shell.dart';
import 'package:ptglobal_app/features/staff/students/student_detail_screen.dart';
import 'package:ptglobal_app/features/staff/students/student_form_screen.dart';
import 'package:ptglobal_app/features/staff/students/student_import_screen.dart';
import 'package:ptglobal_app/features/staff/students/students_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Object?, Map<String, dynamic>)>[];
  bool canApprove = true;
  bool canDelete = false;
  bool canCreate = false;
  bool broken = false;
  Map<String, dynamic>? saveErrors;
  String approval = 'pending';

  Map<String, dynamic> detail() => {
    'id': 7,
    'name': 'Asha Patel',
    'campus': 'Demo School',
    'email': 'asha@example.test',
    'phone': '9000000001',
    'badges': [
      approval == 'approved' ? 'Approved' : 'Pending',
      'Active',
      'Website',
      'School',
    ],
    'approval': approval,
    'otp_verified': false,
    'sections': [
      {
        'title': 'Account',
        'rows': [
          ['Full name', 'Asha Patel'],
          ['Mobile', '9000000001'],
        ],
      },
      {
        'title': 'Campus',
        'rows': [
          ['Track', 'School'],
          ['Class / Grade', '7'],
        ],
      },
    ],
    'can': {
      'approve': canApprove,
      'reject': canApprove,
      'update': true,
      'delete': canDelete,
      'password': true,
      'verify_otp': true,
    },
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.data, o.queryParameters));
    var status = 200;
    var ok = true;
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic>? errors;
    switch (o.path) {
      case '/console/students' when broken:
        status = 500;
        message = 'boom';
      case '/console/students':
        final tab = o.queryParameters['approval_tab'];
        final search = '${o.queryParameters['search'] ?? ''}';
        final rows = [
          if (search.isEmpty || 'asha'.contains(search.toLowerCase()))
            {
              'id': 7,
              'name': 'Asha Patel',
              'email': 'asha@example.test',
              'track': 'school',
              'campus': 'Demo School',
              'source': 'Website',
              'approval': 'pending',
              'approval_label': 'Pending',
              'active': true,
              'otp_verified': false,
            },
          if (tab != 'pending' && search.isEmpty)
            {
              'id': 8,
              'name': 'Ravi Shah',
              'email': 'ravi@example.test',
              'track': 'school',
              'campus': 'Demo School',
              'source': 'CSV',
              'approval': 'approved',
              'approval_label': 'Approved',
              'active': true,
              'otp_verified': true,
            },
        ];
        data = {
          'students': rows,
          'counts': {'all': 2, 'pending': 1, 'approved': 1, 'rejected': 0},
          'can': {'create': canCreate, 'import': canCreate, 'verify_otp': true},
        };
        if (o.method == 'POST') {
          if (saveErrors != null) {
            status = 422;
            ok = false;
            errors = saveErrors;
          } else {
            status = 201;
            message = 'Student added.';
            data = {'id': 9};
          }
        }
      case '/console/students/form':
        data = {
          'scope': 'school',
          'schools': [
            {'id': 1, 'name': 'Demo School'},
          ],
          'colleges': <Object>[],
          'can': {'create': true, 'import': true},
          'sample_url': 'http://x/samples/student.csv',
        };
      case '/console/students/7/form':
        data = {
          'id': 7,
          'name': 'Asha Patel',
          'email': 'asha@example.test',
          'phone': '9000000001',
          'whatsapp': '9000000001',
          'student_track': 'school',
          'school_id': 1,
          'school_name': 'Demo School',
          'board_id': 2,
          'board_name': 'GSEB',
          'medium_id': 3,
          'medium_name': 'English',
          'grade_id': 4,
          'grade_name': '7',
          'country_id': 5,
          'country_name': 'India',
          'state_id': 6,
          'state_name': 'Gujarat',
          'city_id': 8,
          'city_name': 'Ahmedabad',
          'address': '12 Station Road',
          'pincode': '380001',
          'status': 1,
        };
      case '/masters/boards':
        data = {
          'results': [
            {'id': 2, 'text': 'GSEB'},
          ],
        };
      case '/console/students/7':
        if (o.method == 'PUT') {
          message = 'Student updated.';
          data = {'id': 7};
        } else if (o.method == 'DELETE') {
          message = 'Student deleted.';
        } else {
          data = detail();
        }
      case '/console/students/7/approve':
        approval = 'approved';
        message = 'Student approved.';
        data = detail();
      case '/console/students/7/reject':
        if ('${(o.data as Map)['reason']}'.isEmpty) {
          status = 422;
          ok = false;
          errors = {
            'reason': ['The reason field is required.'],
          };
        } else {
          approval = 'rejected';
          message = 'Student rejected.';
          data = detail();
        }
      case '/console/students/verify-otp':
        message = '1 student(s) OTP verified and approved.';
        data = {'verified': 1, 'skipped': 0};
      case '/dashboard':
        data = {};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': ok,
        'message': message,
        'data': data,
        'errors': ?errors,
        'meta': {'last_page': 1},
      }),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _run(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms; i += 100) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _Server server;

  setUp(() {
    server = _Server();
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> show(WidgetTester t, Widget home, AuthUser user) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 780);
    addTearDown(t.view.reset);
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        appVersionProvider.overrideWith((_) async => '1.0.0'),
        apiProvider.overrideWithValue(
          ApiClient(
            readToken: () => 't',
            dio: Dio(
              BaseOptions(
                baseUrl: 'http://x/api/v1',
                validateStatus: (_) => true,
              ),
            )..httpClientAdapter = server,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .signIn(AuthResult('t', user));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAdminTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await _run(t);
  }

  Future<void> done(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await _run(t, 600);
  }

  const principal = AuthUser(
    id: 5,
    name: 'Prakash',
    permissions: {'student.view', 'student.approve', 'student.reject'},
  );

  test('a module shows only for a role that has its permission', () {
    expect(modulesFor(null), isEmpty);
    expect(modulesFor(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(modulesFor(principal).map((m) => m.id), ['Students']);
  });

  testWidgets('Manage appears for a role with student.view, not otherwise', (
    t,
  ) async {
    await show(t, const StaffShell(), principal);
    expect(
      find.widgetWithText(NavigationDestination, 'Manage'),
      findsOneWidget,
    );
    await done(t);
    await show(t, const StaffShell(), const AuthUser(id: 6, name: 'T'));
    expect(find.widgetWithText(NavigationDestination, 'Manage'), findsNothing);
    await done(t);
  });

  testWidgets('the list shows tabs with counts, rows and the server query', (
    t,
  ) async {
    await show(t, const StudentsScreen(), principal);
    expect(find.byKey(const ValueKey('tab-all')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-pending')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-approved')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('tab-rejected'), skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('Ravi Shah'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('tab-pending')));
    await _run(t);
    expect(server.calls.last.$4['approval_tab'], 'pending');
    expect(find.text('Ravi Shah'), findsNothing);
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('search goes to the server', (t) async {
    await show(t, const StudentsScreen(), principal);
    await t.enterText(find.byType(TextField), 'asha');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await _run(t);
    expect(server.calls.last.$4['search'], 'asha');
    await done(t);
  });

  testWidgets('a student can be picked for OTP verify and sent', (t) async {
    await show(t, const StudentsScreen(), principal);
    expect(find.byType(Checkbox), findsNothing);
    await t.tap(find.byTooltip('Select students'));
    await _run(t, 300);
    // Only the one who is not verified yet can be ticked.
    final boxes = t.widgetList<Checkbox>(find.byType(Checkbox)).toList();
    expect(boxes.map((b) => b.onChanged != null), [true, false]);
    await t.tap(find.byType(Checkbox).first);
    await _run(t, 300);
    expect(find.text('1 selected'), findsOneWidget);
    await t.tap(find.text('Verify OTP (1)'));
    await _run(t, 300);
    // It asks first; nothing is sent until then.
    expect(server.calls.where((c) => c.$2.endsWith('verify-otp')), isEmpty);
    await t.tap(find.text('Verify'));
    await _run(t);
    final post = server.calls.firstWhere(
      (c) => c.$2 == '/console/students/verify-otp',
    );
    expect(post.$3, {
      'ids': [7],
    });
    await done(t);
  });

  testWidgets('the profile shows the web sections and the allowed buttons', (
    t,
  ) async {
    await show(t, const StudentDetailScreen(id: 7), principal);
    expect(find.text('Asha Patel'), findsWidgets);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Campus'), findsWidgets);
    expect(find.text('Class / Grade'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.textContaining('Set password'), findsOneWidget);
    await done(t);
  });

  testWidgets(
    'an approved student has no Approve button, a rejected one no Reject',
    (t) async {
      server.approval = 'approved';
      await show(t, const StudentDetailScreen(id: 7), principal);
      expect(find.text('Approve'), findsNothing);
      expect(find.text('Reject'), findsOneWidget);
      await done(t);
      server.approval = 'rejected';
      await show(t, const StudentDetailScreen(id: 7), principal);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsNothing);
      await done(t);
    },
  );

  testWidgets('without the permission there are no approve / reject buttons', (
    t,
  ) async {
    server.canApprove = false;
    await show(t, const StudentDetailScreen(id: 7), principal);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
    await done(t);
  });

  testWidgets('approve asks for a reason, sends it, and shows the result', (
    t,
  ) async {
    await show(t, const StudentDetailScreen(id: 7), principal);
    await t.tap(find.text('Approve'));
    await _run(t, 300);
    // Empty reason: nothing is sent.
    await t.tap(find.text('Approve').last);
    await _run(t, 300);
    expect(find.text('Enter a reason.'), findsOneWidget);
    expect(server.calls.where((c) => c.$2.endsWith('/approve')), isEmpty);

    await t.enterText(find.byType(TextField).last, 'Documents checked');
    await _run(t, 100);
    expect(
      find.text('Enter a reason.'),
      findsNothing,
      reason: 'the message goes when typing starts',
    );
    await t.tap(find.text('Approve').last);
    await _run(t);
    final post = server.calls.firstWhere((c) => c.$2.endsWith('/approve'));
    expect(post.$3, {'reason': 'Documents checked'});
    expect(find.text('Student approved.'), findsOneWidget);
    await done(t);
  });

  testWidgets('the Track filter shows only to a person with both tracks', (
    t,
  ) async {
    const schoolOnly = AuthUser(
      id: 6,
      name: 'S',
      permissions: {'student.view'},
      schoolIds: [1],
    );
    await show(t, const StudentsScreen(), schoolOnly);
    await t.tap(find.byTooltip('Filters'));
    await _run(t, 500);
    expect(find.text('OTP'), findsOneWidget);
    expect(find.text('Track'), findsNothing);
    await done(t);
    await show(t, const StudentsScreen(), principal);
    await t.tap(find.byTooltip('Filters'));
    await _run(t, 500);
    expect(find.text('Track'), findsOneWidget);
    await done(t);
  });

  testWidgets('with one campus the rows do not repeat its name', (t) async {
    const one = AuthUser(
      id: 6,
      name: 'S',
      permissions: {'student.view'},
      schoolIds: [1],
    );
    await show(t, const StudentsScreen(), one);
    expect(find.textContaining('Demo School'), findsNothing);
    expect(find.textContaining('School · Website'), findsWidgets);
    await done(t);
    await show(t, const StudentsScreen(), principal);
    expect(find.textContaining('Demo School'), findsWidgets);
    await done(t);
  });

  testWidgets('a list that could not load shows no made-up counts', (t) async {
    server.broken = true;
    await show(t, const StudentsScreen(), principal);
    expect(find.text('Could not load'), findsOneWidget);
    expect(find.text('Loading…'), findsNothing);
    // The tabs have words only: no "0" pretending to be a count.
    expect(find.text('0'), findsNothing);
    await done(t);
  });

  testWidgets('Add and Import show only when the server allows them', (
    t,
  ) async {
    await show(t, const StudentsScreen(), principal);
    expect(find.text('Add student'), findsNothing);
    expect(find.byTooltip('Import CSV'), findsNothing);
    await done(t);
    server.canCreate = true;
    await show(t, const StudentsScreen(), principal);
    expect(find.text('Add student'), findsOneWidget);
    expect(find.byTooltip('Import CSV'), findsOneWidget);
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('adding fills the only campus and shows the server errors', (
    t,
  ) async {
    server.saveErrors = {
      'pincode': ['The pincode field must be 6 digits.'],
    };
    await show(t, const StudentFormScreen(), principal);
    expect(find.text('Demo School'), findsOneWidget);
    // Class waits for board and medium.
    expect(find.text('Select the field above first'), findsWidgets);
    await t.enterText(find.byType(TextField).first, 'New Student');
    await t.tap(find.widgetWithText(FilledButton, 'Add student'));
    await _run(t);
    final post = server.calls.firstWhere((c) => c.$1 == 'POST');
    final body = post.$3! as Map;
    expect(body['name'], 'New Student');
    expect(body['school_id'], 1);
    expect(body['student_track'], 'school');
    expect(body['status'], 1);
    expect(body.containsKey('password'), isTrue);
    expect(find.text('The pincode field must be 6 digits.'), findsWidgets);
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('editing keeps every saved value and sends no password', (
    t,
  ) async {
    await show(t, const StudentFormScreen(id: 7), principal);
    expect(find.text('GSEB'), findsOneWidget);
    expect(find.text('Ahmedabad', skipOffstage: false), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Asha Shah');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final put = server.calls.firstWhere((c) => c.$1 == 'PUT');
    final body = put.$3! as Map;
    expect(body['name'], 'Asha Shah');
    expect(
      [body['board_id'], body['medium_id'], body['grade_id'], body['city_id']],
      [2, 3, 4, 8],
    );
    expect(body.containsKey('password'), isFalse);
    await done(t);
  });

  testWidgets('leaving a changed form asks first', (t) async {
    await show(t, const StudentFormScreen(), principal);
    await t.enterText(find.byType(TextField).first, 'Half typed');
    await _run(t, 200);
    await t.tap(find.byTooltip('Close'));
    await _run(t, 300);
    expect(find.text('Discard changes?'), findsOneWidget);
    await done(t);
  });

  testWidgets('delete is offered only when allowed, and asks first', (t) async {
    await show(t, const StudentDetailScreen(id: 7), principal);
    expect(find.byTooltip('More'), findsNothing);
    await done(t);
    server.canDelete = true;
    await show(t, const StudentDetailScreen(id: 7), principal);
    await t.tap(find.byTooltip('More'));
    await _run(t, 300);
    await t.tap(find.text('Delete student'));
    await _run(t, 300);
    expect(server.calls.where((c) => c.$1 == 'DELETE'), isEmpty);
    await t.tap(find.widgetWithText(TextButton, 'Delete student'));
    await _run(t);
    expect(server.calls.where((c) => c.$1 == 'DELETE'), hasLength(1));
    await done(t);
  });

  testWidgets('import shows the two steps and waits for a file', (t) async {
    await show(t, const StudentImportScreen(), principal);
    expect(find.text('Sample CSV'), findsOneWidget);
    expect(find.text('Choose a CSV file'), findsOneWidget);
    final button = t.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(t.takeException(), isNull);
    await done(t);
  });
}
