// The admin console's Contests pages on the phone: tabs, list, details, status and delete by permission.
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
import 'package:ptglobal_app/features/staff/contests/ceremony_screen.dart';
import 'package:ptglobal_app/features/staff/contests/contest_detail_screen.dart';
import 'package:ptglobal_app/features/staff/contests/contest_entries_screen.dart';
import 'package:ptglobal_app/features/staff/contests/contest_form_screen.dart';
import 'package:ptglobal_app/features/staff/contests/contest_questions_screen.dart';
import 'package:ptglobal_app/features/staff/contests/contest_entry_details.dart';
import 'package:ptglobal_app/features/staff/contests/contests_screen.dart';
import 'package:ptglobal_app/features/staff/contests/registrations_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool edit = true;
  bool del = true;
  bool approve = true;
  bool tabs = true;
  bool published = false;
  bool blockedCert = false;
  bool ceremonyEdit = true;
  bool qAdd = true;
  bool qEdit = true;
  bool formAdd = true;
  Object? lastBody;

  Map<String, dynamic> row(int id, String name, String l) => {
    'id': id,
    'name': name,
    'code': 'QZ$id',
    'type_label': 'Quiz',
    'audience_label': 'School',
    'fee_label': 'Free',
    'lifecycle': l,
    'lifecycle_label': l[0].toUpperCase() + l.substring(1),
    'window': '1 Jan – 5 Jan',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    final can = {'add': formAdd, 'edit': edit, 'delete': del};
    if (o.path == '/console/contests' && o.method == 'GET') {
      final st = o.queryParameters['status'];
      data = {
        'counts': {'all': 2, 'draft': 1, 'open': 1, 'closed': 0},
        'statuses': [
          {'key': 'draft', 'label': 'Draft'},
          {'key': 'open', 'label': 'Open'},
          {'key': 'closed', 'label': 'Closed'},
        ],
        'can': can,
        'contests': [
          if (st == null || st == 'draft') row(1, 'Alpha Quiz', 'draft'),
          if (st == null || st == 'open') row(2, 'Beta Quiz', 'open'),
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    } else if (o.path == '/console/contests/1' && o.method == 'GET') {
      data = {
        'contest': {
          ...row(1, 'Alpha Quiz', 'draft'),
          'organised_by': 'PT Global',
          'categories': [
            {'name': 'Junior'},
          ],
          'levels': [
            {'name': 'Level 1'},
          ],
          'fees': [
            {
              'country': 'India',
              'board': 'CBSE',
              'currency': 'INR',
              'amount': '100',
            },
          ],
        },
        'stats': {
          'registrations': 7,
          'confirmed': 5,
          'pending': 2,
          'collected': 500,
          'currency': 'INR',
          'certificates': 2,
        },
        'can': can,
        'tabs': {
          'registrations': tabs,
          'attempts': tabs,
          'results': tabs,
          'certificates': tabs,
          'ceremony': tabs,
          'questions': tabs,
        },
      };
    } else if (o.path == '/console/contests/1/registrations' &&
        o.method == 'GET') {
      data = {
        'contest': {'id': 1, 'name': 'Alpha Quiz', 'paid': true},
        'counts': {'all': 2, 'Confirmed': 1, 'Pending': 1, 'Cancelled': 0},
        'can': {'approve_payment': approve},
        'registrations': [
          {
            'id': 11,
            'student': 'Asha Patel',
            'campus': 'Lotus School',
            'category': 'Junior',
            'reg_status': 'Confirmed',
            'pay_status': 'Paid',
            'pay_status_key': 'paid',
            'amount': 'INR 100.00',
          },
          {
            'id': 12,
            'student': 'Ravi Shah',
            'campus': 'Lotus School',
            'category': 'Junior',
            'reg_status': 'Pending',
            'pay_status': 'Payment pending',
            'pay_status_key': 'pending',
            'amount': 'INR 100.00',
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    } else if (o.path == '/console/contests/1/registrations/approve-paid') {
      lastBody = o.data;
      message = '1 student(s) marked paid from the school deposit.';
    } else if (o.path == '/console/contests/1/attempts/5') {
      data = {
        'student': 'Asha Patel',
        'level': 'Level 1',
        'category': 'Junior',
        'status': 'Submitted',
        'passed': true,
        'percent': 75,
        'score': 15,
        'max_score': 20,
        'pass_percent': 40,
        'answers_count': 20,
        'questions_count': 20,
        'time_label': '12m',
        'email': 'a@x.test',
        'campus': 'Lotus School',
        'ranks': {'national': 1},
        'subject_scores': [
          {
            'subject': 'Maths',
            'questions': 10,
            'score': 8,
            'max': 10,
            'percent': 80,
          },
        ],
        'certificate_blocked': blockedCert,
        'certificate_block_reason': blockedCert ? 'Cheating' : null,
        'can': {'block_certificate': true},
      };
    } else if (o.path == '/console/contests/1/attempts/5/certificate-block') {
      lastBody = o.data;
      blockedCert = (o.data as Map)['blocked'] == true;
      message = 'Certificate blocked for this attempt.';
    } else if (o.path == '/console/contests/1/submissions/9' &&
        o.method == 'GET') {
      data = {
        'student': 'Entry ABC',
        'file_reference': 'FILE-9',
        'status': 'Accepted',
        'file_name': 'Entry ABC',
        'size_label': '12 KB',
        'can_manage': true,
        'can_be_exhibited': true,
        'can_be_winner': true,
        'can_replace_file': true,
        'file_url': 'http://x/file',
        'category': 'Junior',
      };
    } else if (o.path == '/console/contests/1/submissions/9/exhibit') {
      lastBody = o.data;
      message = 'Winner flag saved for Results.';
    } else if (o.path == '/console/contests/1/attempts') {
      data = {
        'counts': {'all': 1, 'Submitted': 1, 'In progress': 0},
        'attempts': [
          {
            'id': 5,
            'student': 'Asha Patel',
            'level': 'Level 1',
            'category': 'Junior',
            'status': 'Submitted',
            'passed': true,
            'score': 15,
            'max_score': 20,
            'percent': 75,
            'time': '12m',
            'has_certificate': true,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/contests/1/submissions' &&
        o.method == 'GET') {
      data = {
        'counts': {'all': 1, 'Submitted': 1},
        'statuses': ['Submitted'],
        'submissions': [
          {
            'id': 9,
            'student': 'Entry ABC',
            'reference': 'FILE-9',
            'category': 'Junior',
            'status': 'Submitted',
            'can_accept': true,
            'can_reject': true,
            'can_final_accept': false,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/contests/1/submissions/9/status') {
      lastBody = o.data;
      message = 'Submission accepted for jury review.';
    } else if (o.path == '/console/contests/1/results' && o.method == 'GET') {
      data = {
        'upload': false,
        'published': published,
        'can': {'publish': true},
        'results': [
          {
            'id': 5,
            'student': 'Asha Patel',
            'level': 'Level 1',
            'percent': 75,
            'rank': 1,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/contests/1/results/publish') {
      published = true;
      message = 'Results published.';
    } else if (o.path == '/console/contests/1/staff-certificate-block') {
      lastBody = o.data;
      message = 'Certificate blocked for this contest.';
    } else if (o.path == '/console/contests/1/ceremony' && o.method == 'GET') {
      data = {
        'contest': {'id': 1, 'name': 'Alpha Quiz'},
        'can': {'edit': ceremonyEdit},
        'limits': {'sections': 20, 'items': 24},
        'ceremony': {
          'title': 'Award Night',
          'ceremony_date': '2026-12-20',
          'venue': 'City Hall',
          'intro': 'Welcome',
          'is_published': false,
          'sections': [
            {
              'heading': 'Highlights',
              'kind': 'text',
              'body': 'It was great.',
              'items': [],
            },
            {
              'heading': 'Words',
              'kind': 'testimonials',
              'items': [
                {
                  'title': 'Asha',
                  'subtitle': 'Lotus School',
                  'body': 'Loved it',
                },
              ],
            },
          ],
        },
      };
    } else if (o.path == '/console/contests/1/ceremony') {
      lastBody = o.data;
      message = 'Ceremony page saved.';
    } else if (o.path == '/console/contests/1/certificates') {
      data = {
        'total': 2,
        'can': {'manage': true},
        'certificates': [
          {
            'id': 2,
            'name': 'Mr Teacher',
            'campus': 'Lotus School',
            'group': 'Teachers',
            'type': 'Participation',
            'staff': true,
            'user_id': 7,
            'blocked': false,
          },
          {
            'id': 1,
            'name': 'Asha Patel',
            'campus': 'Lotus School',
            'group': 'Level 1',
            'type': 'Merit',
            'score': 75,
            'issued_at': '01 Dec 2026, 10:00',
            'blocked': false,
            'view_url': 'http://x/c/1',
            'pdf_url': 'http://x/c/1/pdf',
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/contests/form-options') {
      data = {
        'types': [
          {'key': 'quiz', 'label': 'Quiz'},
          {'key': 'essay', 'label': 'Essay'},
        ],
        'audiences': [
          {'key': 'school', 'label': 'School'},
          {'key': 'college', 'label': 'College'},
        ],
        'fee_types': [
          {'key': 'free', 'label': 'Free'},
          {'key': 'paid', 'label': 'Paid'},
        ],
        'lifecycle': [
          {'key': 'draft', 'label': 'Draft'},
          {'key': 'open', 'label': 'Open'},
        ],
        'jury_modes': [
          {'key': 'online', 'label': 'Online'},
        ],
        'academic_years': [
          {'id': 1, 'name': '2026-27'},
        ],
        'categories': [
          {'id': 3, 'name': 'Junior'},
        ],
        'quiz_levels': [
          {'id': 4, 'name': 'Level One'},
        ],
        'countries': [
          {'id': 1, 'name': 'India'},
        ],
        'boards': [
          {'id': 2, 'name': 'CBSE', 'country_id': 1},
        ],
        'states': [],
        'mediums': [],
        'universities': [],
        'page_kinds': [
          {'key': 'text', 'label': 'Text'},
          {'key': 'table', 'label': 'Table'},
        ],
        'page_placements': [
          {'key': 'info', 'label': 'Info tab'},
          {'key': 'award', 'label': 'Award tab'},
        ],
      };
    } else if (o.path == '/console/contests/1/form') {
      data = {
        'name': 'Alpha Quiz',
        'code': 'QZ1',
        'type': 'quiz',
        'audience': 'school',
        'fee_type': 'free',
        'lifecycle_status': 'open',
        'jury_mode': 'online',
        'description': '<p>Keep <b>this</b></p>',
        'student_instructions': '',
        'is_featured': true,
        'show_on_country_profile': true,
        'show_question_classification': true,
        'featured_sort_order': 0,
        'contest_category_ids': [3],
        'quiz_level_ids': [4],
        'contest_fees': [],
        'registration_start_at': '2026-11-12T00:00',
        'visibility_city_ids': [],
        'schedule_windows': [
          {
            'quiz_level_id': 4,
            'quiz_level_name': 'Level One',
            'country_id': 1,
            'country_name': 'India',
            'starts_at': '2026-12-01T09:00',
            'ends_at': '2026-12-02T09:00',
          },
        ],
        'reading_materials': [
          {
            'id': 7,
            'title': 'Syllabus',
            'quiz_level_id': 4,
            'quiz_level_name': 'Level One',
            'external_url': 'https://x.test/s',
          },
        ],
        'page_sections': [
          {
            'heading': 'Prizes',
            'kind': 'text',
            'placement': 'info',
            'body': '<p>Gold</p>',
            'columns': [],
            'rows': [],
          },
        ],
      };
    } else if (o.path == '/console/contests' && o.method == 'POST' ||
        o.path == '/console/contests/1/update') {
      lastBody = o.data;
      message = 'Contest saved.';
      data = {'id': 9};
    } else if (o.path == '/console/contests/1/questions') {
      data = {
        'contest': {'id': 1, 'name': 'Alpha Quiz'},
        'can': {'add': qAdd, 'edit': qEdit},
        'caps': {
          'min_duration_minutes': 5,
          'max_duration_minutes': 300,
          'max_attempts': 20,
        },
        'levels': [
          {
            'id': 4,
            'name': 'Level One',
            'questions': 1,
            'pass_percent': 40,
            'duration_minutes': 20,
            'shuffle_questions': true,
            'max_attempts': 1,
            'instructions': 'Read well',
          },
        ],
      };
    } else if (o.path == '/console/contests/1/questions/attached') {
      data = {
        'questions': [
          {
            'id': 90,
            'question_id': 5,
            'code': 'Q5',
            'title': 'What is 2 + 2?',
            'type': 'MCQ',
            'subject': 'Maths',
            'effective_marks': 2,
          },
        ],
      };
    } else if (o.path == '/console/contests/1/questions/5') {
      data = {
        'id': 5,
        'code': 'Q5',
        'type_label': 'MCQ',
        'statement': '<p>What is 2 + 2?</p>',
        'marks': 2,
        'options': [
          {'option_text': '3', 'is_correct': false},
          {'option_text': '4', 'is_correct': true},
        ],
      };
    } else if (o.path == '/console/contests/1/questions/filter-options') {
      data = {
        'types': [
          {'id': 'mcq', 'name': 'MCQ'},
          {'id': 'essay', 'name': 'Essay'},
        ],
        'tracks': [
          {'id': 'school', 'name': 'School'},
          {'id': 'college', 'name': 'College'},
        ],
        'countries': [
          {'id': 1, 'name': 'India'},
        ],
        'boards': o.queryParameters['country_id'] == null
            ? <Object>[]
            : [
                {'id': 9, 'name': 'CBSE'},
              ],
        'bloom_levels': [
          {'id': 2, 'name': 'Apply'},
        ],
      };
    } else if (o.path == '/console/contests/1/questions/bank') {
      data = {
        'questions': [
          {
            'id': 8,
            'code': 'Q8',
            'title': 'Capital of India?',
            'type': 'MCQ',
            'scope': 'GK',
            'marks': 1,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.path == '/console/contests/1/questions/attach' ||
        o.path == '/console/contests/1/questions/detach' ||
        o.path == '/console/contests/1/questions/levels/4/settings') {
      lastBody = o.data;
      message = 'Saved.';
    } else if (o.path == '/console/contests/1/status') {
      lastBody = o.data;
      message = 'Status updated.';
    } else if (o.path == '/console/contests/1' && o.method == 'DELETE') {
      message = 'Contest deleted.';
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': message,
        'data': data,
        'meta': meta,
      }),
      200,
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

  Future<void> show(WidgetTester t, Widget home, AuthUser user) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 900);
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

  const user = AuthUser(id: 1, name: 'A', permissions: {'contest.view'});

  test('Contests show only for contest.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), [
      'Contests',
      'Contest FAQ',
      'Art inquiries',
    ]);
  });

  testWidgets('the list shows the tabs and opens a contest', (t) async {
    server = _Server();
    await show(t, const ContestsScreen(), user);
    expect(find.text('Alpha Quiz'), findsOneWidget);
    expect(find.text('Beta Quiz'), findsOneWidget);
    await t.tap(find.text('Alpha Quiz'));
    await _run(t);
    expect(find.text('PT Global'), findsOneWidget);
    expect(find.text('Junior'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    await done(t);
  });

  testWidgets('Status and Delete show only when permitted', (t) async {
    server = _Server();
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await done(t);
    server = _Server()..del = false;
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    await done(t);
    server = _Server()
      ..edit = false
      ..del = false;
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.text('Status'), findsNothing);
    await done(t);
  });

  testWidgets('changing the status sends the new status', (t) async {
    server = _Server();
    await show(t, const ContestDetailScreen(id: 1), user);
    await t.tap(find.text('Status'));
    await _run(t, 600);
    await t.tap(find.text('Open'));
    await _run(t);
    expect((server.lastBody as Map)['lifecycle_status'], 'open');
    await done(t);
  });

  testWidgets('delete asks first, then calls the server', (t) async {
    server = _Server();
    await show(t, const ContestDetailScreen(id: 1), user);
    await t.tap(find.text('Delete'));
    await _run(t, 600);
    expect(find.text('Delete this contest?'), findsOneWidget);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('Registrations opens from the contest only with the tab', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.text('Registrations'), findsWidgets);
    await t.tap(
      find.text('7 registered').evaluate().isEmpty
          ? find.text('Registrations').first
          : find.text('7 registered'),
    );
    await _run(t);
    await done(t);
    server = _Server()..tabs = false;
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.text('Sections'), findsNothing);
    await done(t);
  });

  testWidgets('the registrations list marks unpaid students paid', (t) async {
    server = _Server();
    await show(t, const RegistrationsScreen(id: 1, name: 'Alpha Quiz'), user);
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('Ravi Shah'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget); // only the unpaid one
    await t.tap(find.text('Ravi Shah'));
    await _run(t, 300);
    await t.tap(find.text('Mark 1 paid'));
    await _run(t, 600);
    await t.tap(find.text('Mark paid'));
    await _run(t);
    expect((server.lastBody as Map)['registration_ids'], [12]);
    await done(t);
  });

  testWidgets('without the payment permission there are no checkboxes', (
    t,
  ) async {
    server = _Server()..approve = false;
    await show(t, const RegistrationsScreen(id: 1, name: 'Alpha Quiz'), user);
    expect(find.byType(Checkbox), findsNothing);
    await done(t);
  });

  testWidgets('attempts show score, pass and certificate', (t) async {
    server = _Server();
    await show(
      t,
      const ContestEntriesScreen(
        id: 1,
        name: 'Alpha Quiz',
        tab: EntriesTab.attempts,
      ),
      user,
    );
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('Passed'), findsOneWidget);
    expect(find.textContaining('75%'), findsOneWidget);
    expect(find.text('Certificate'), findsOneWidget);
    await done(t);
  });

  testWidgets(
    'submission buttons follow the server flags and send the action',
    (t) async {
      server = _Server();
      await show(
        t,
        const ContestEntriesScreen(
          id: 1,
          name: 'Alpha Quiz',
          tab: EntriesTab.submissions,
        ),
        user,
      );
      expect(find.text('Entry ABC'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Final accept'), findsNothing);
      await t.tap(find.text('Accept'));
      await _run(t);
      expect((server.lastBody as Map)['action'], 'accept');
      await done(t);
    },
  );

  testWidgets('results can be published after a confirm', (t) async {
    server = _Server();
    await show(
      t,
      const ContestEntriesScreen(
        id: 1,
        name: 'Alpha Quiz',
        tab: EntriesTab.results,
      ),
      user,
    );
    expect(find.text('Not published'), findsOneWidget);
    expect(find.text('Rank #1'), findsOneWidget);
    await t.tap(find.text('Publish'));
    await _run(t, 600);
    expect(find.text('Publish results?'), findsOneWidget);
    await t.tap(find.text('Publish').last);
    await _run(t);
    expect(server.calls.any((c) => c.$2.endsWith('/results/publish')), isTrue);
    expect(find.text('Published'), findsOneWidget);
    await done(t);
  });

  testWidgets('certificates list shows the holder and links', (t) async {
    server = _Server();
    await show(
      t,
      const ContestEntriesScreen(
        id: 1,
        name: 'Alpha Quiz',
        tab: EntriesTab.certificates,
      ),
      user,
    );
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    // Only campus staff can be blocked, and only with the permission.
    expect(find.text('Block'), findsOneWidget);
    expect(find.text('Issue campus certificates'), findsOneWidget);
    await t.tap(find.text('Block'));
    await _run(t, 600);
    await t.enterText(find.byType(TextField).last, 'Left the school');
    await t.tap(find.text('Block').last);
    await _run(t);
    expect(server.lastBody, {
      'user_id': 7,
      'blocked': true,
      'reason': 'Left the school',
    });
    await done(t);
  });

  testWidgets('the contest page lists only the sections the role has', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.text('Quiz attempts'), findsOneWidget);
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Certificates'), findsWidgets);
    await done(t);
  });

  testWidgets('attempt detail shows ranks and subjects; Block asks a reason', (
    t,
  ) async {
    server = _Server();
    await show(t, const AttemptDetailScreen(id: 1, attempt: 5), user);
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('Maths'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    await t.drag(find.byType(ListView).first, const Offset(0, -1500));
    await _run(t, 300);
    await t.tap(find.text('Block certificate'));
    await _run(t, 600);
    await t.enterText(find.byType(TextField), 'Cheating');
    await t.tap(find.text('Block'));
    await _run(t);
    expect(server.lastBody, {'blocked': true, 'reason': 'Cheating'});
    await done(t);
  });

  testWidgets('entry detail saves the winner flag', (t) async {
    server = _Server();
    await show(t, const SubmissionDetailScreen(id: 1, submission: 9), user);
    expect(find.text('Entry ABC'), findsWidgets);
    await t.scrollUntilVisible(find.text('Gallery and winner'), 300);
    await t.tap(find.text('Gallery and winner'));
    await _run(t, 600);
    await t.tap(find.text('Winner'));
    await _run(t, 300);
    await t.enterText(find.widgetWithText(TextField, 'Rank (1, 2, 3...)'), '2');
    await t.tap(find.text('Save'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['is_winner'], true);
    expect(b['winner_rank'], 2);
    await done(t);
  });

  testWidgets('ceremony page loads, edits and saves the sections as JSON', (
    t,
  ) async {
    server = _Server();
    await show(t, const CeremonyScreen(id: 1, name: 'Alpha Quiz'), user);
    expect(find.text('Award Night'), findsOneWidget);
    expect(find.text('Highlights'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), 'Town Hall');
    await _run(t, 300);
    await t.tap(find.text('Save ceremony page'));
    await _run(t);
    final form = server.lastBody as FormData;
    final f = {for (final e in form.fields) e.key: e.value};
    expect(f['venue'], 'Town Hall');
    expect(f['ceremony_date'], '2026-12-20');
    expect(f['is_published'], '0');
    final secs = jsonDecode(f['sections']!) as List;
    expect(secs.length, 2);
    final items = (secs[1] as Map<String, dynamic>)['items'] as List;
    expect((items[0] as Map<String, dynamic>)['body'], 'Loved it');
    await done(t);
  });

  testWidgets('without edit permission the ceremony page is read only', (
    t,
  ) async {
    server = _Server()..ceremonyEdit = false;
    await show(t, const CeremonyScreen(id: 1, name: 'Alpha Quiz'), user);
    expect(find.text('Save ceremony page'), findsNothing);
    expect(
      find.text('Your role can see this page but not change it.'),
      findsOneWidget,
    );
    await done(t);
  });

  testWidgets('questions: level settings, list, detail and remove', (t) async {
    server = _Server();
    await show(
      t,
      const ContestQuestionsScreen(id: 1, name: 'Alpha Quiz'),
      user,
    );
    expect(find.text('Level One'), findsWidgets);
    expect(find.text('20 minutes'), findsOneWidget);
    expect(find.text('What is 2 + 2?'), findsOneWidget);
    await t.tap(find.text('What is 2 + 2?'));
    await _run(t);
    expect(find.text('4'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await _run(t);
    await t.tap(find.byTooltip('Remove question'));
    await _run(t);
    await t.tap(find.text('Remove'));
    await _run(t);
    expect((server.lastBody as Map)['id'], 90);
    await done(t);
  });

  testWidgets('questions: settings save sends the level values', (t) async {
    server = _Server();
    await show(
      t,
      const ContestQuestionsScreen(id: 1, name: 'Alpha Quiz'),
      user,
    );
    await t.tap(find.text('Edit level settings'));
    await _run(t);
    await t.enterText(find.byType(TextField).first, '30');
    await t.tap(find.text('Save'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['duration_minutes'], 30);
    expect(b['max_attempts'], 1);
    expect(b['shuffle_questions'], true);
    await done(t);
  });

  testWidgets('questions: a time outside the limits is stopped', (t) async {
    server = _Server();
    await show(
      t,
      const ContestQuestionsScreen(id: 1, name: 'Alpha Quiz'),
      user,
    );
    await t.tap(find.text('Edit level settings'));
    await _run(t);
    await t.enterText(find.byType(TextField).first, '2');
    await t.tap(find.text('Save'));
    await _run(t);
    expect(
      find.text('Time must be between 5 and 300 minutes.'),
      findsOneWidget,
    );
    expect(server.lastBody, isNull);
    await done(t);
  });

  testWidgets('questions: the bank attaches the picked ones', (t) async {
    server = _Server();
    await show(
      t,
      const ContestQuestionsScreen(id: 1, name: 'Alpha Quiz'),
      user,
    );
    await t.tap(find.text('Add from question bank'));
    await _run(t);
    await t.tap(find.text('Capital of India?'));
    await _run(t, 300);
    await t.tap(find.text('Add 1 to this level'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['quiz_level_id'], 4);
    expect(b['question_ids'], [8]);
    await done(t);
  });

  testWidgets('questions: the bank filters like the website', (t) async {
    server = _Server();
    await show(
      t,
      const ContestQuestionsScreen(id: 1, name: 'Alpha Quiz'),
      user,
    );
    await t.tap(find.text('Add from question bank'));
    await _run(t);
    await t.tap(find.byTooltip('Filter'));
    await _run(t);
    // Board waits for a country, as on the website.
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Question type'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 300);
    await t.tap(find.text('Essay'));
    await _run(t);
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Country'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 300);
    await t.tap(find.text('India'));
    await _run(t);
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Board'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 300);
    await t.tap(find.text('CBSE'));
    await _run(t);
    await t.tap(find.text('Show questions'));
    await _run(t);
    final bank = server.calls.where(
      (c) => c.$2 == '/console/contests/1/questions/bank',
    );
    final q = bank.last.$3;
    expect(q['type'], 'essay');
    expect(q['country_id'], 1);
    expect(q['board_id'], 9);
    expect(find.byTooltip('Filter (3)'), findsOneWidget);
    await done(t);
  });

  testWidgets('questions: read only without add / edit permission', (t) async {
    server = _Server()
      ..qAdd = false
      ..qEdit = false;
    await show(
      t,
      const ContestQuestionsScreen(id: 1, name: 'Alpha Quiz'),
      user,
    );
    expect(find.text('What is 2 + 2?'), findsOneWidget);
    expect(find.text('Edit level settings'), findsNothing);
    expect(find.text('Add from question bank'), findsNothing);
    expect(find.byTooltip('Remove question'), findsNothing);
    await done(t);
  });

  Map<String, dynamic> sentData() {
    final form = server.lastBody as FormData;
    return jsonDecode(form.fields.firstWhere((f) => f.key == 'data').value)
        as Map<String, dynamic>;
  }

  Future<void> tapText(WidgetTester t, String text) async {
    await Scrollable.ensureVisible(
      t.element(find.text(text).first),
      alignment: 0.5,
    );
    await t.pump();
    await t.tap(find.text(text).first);
    await _run(t, 400);
  }

  Future<void> tapSelect(WidgetTester t, String label) async {
    final box = find
        .descendant(
          of: find.widgetWithText(AdmSelect, label),
          matching: find.byType(InkWell),
        )
        .first;
    await Scrollable.ensureVisible(t.element(box), alignment: 0.5);
    await t.pump();
    await t.tap(box);
    await _run(t, 400);
  }

  testWidgets('add contest: empty form is stopped, filled form is sent', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestFormScreen(), user);
    await t.tap(find.text('Add contest').last);
    await _run(t, 300);
    expect(find.text('Please enter the contest name.'), findsOneWidget);
    expect(server.lastBody, isNull);

    await t.enterText(find.byType(TextField).at(0), 'Phone Quiz');
    await t.enterText(find.byType(TextField).at(1), 'PHONE-1');
    await tapSelect(t, 'For');
    await tapText(t, 'College');
    await tapSelect(t, 'Contest categories');
    await tapText(t, 'Junior');
    await tapText(t, 'Done (1)');
    await tapSelect(t, 'Quiz levels');
    await tapText(t, 'Level One');
    await tapText(t, 'Done (1)');
    await t.ensureVisible(find.text('Add contest').last);
    await t.tap(find.text('Add contest').last);
    await _run(t);
    final d = sentData();
    expect(d['name'], 'Phone Quiz');
    expect(d['code'], 'PHONE-1');
    expect(d['audience'], 'college');
    expect(d['type'], 'quiz');
    expect(d['contest_category_ids'], [3]);
    expect(d['quiz_level_ids'], [4]);
    expect(d['fee_type'], 'free');
    expect(d['lifecycle_status'], 'draft');
    expect(d['show_on_country_profile'], true);
    await done(t);
  });

  testWidgets('edit contest: saved values show; untouched text is not resent', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestFormScreen(id: 1), user);
    expect(find.text('Alpha Quiz'), findsWidgets);
    expect(find.text('Keep this'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'Alpha Quiz 2');
    await _run(t, 300);
    await t.ensureVisible(find.text('Save changes'));
    await t.tap(find.text('Save changes'));
    await _run(t);
    final d = sentData();
    expect(d['name'], 'Alpha Quiz 2');
    expect(d.containsKey('code'), isFalse);
    expect(d.containsKey('description'), isFalse);
    expect(d['audience'], 'school');
    expect(d['is_featured'], true);
    expect(d['contest_category_ids'], [3]);
    await done(t);
  });

  testWidgets('edit contest: changed description is sent as paragraphs', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestFormScreen(id: 1), user);
    final desc = find.widgetWithText(TextField, 'Keep this');
    await t.enterText(desc, 'Line one\n\nLine two');
    await _run(t, 300);
    await t.ensureVisible(find.text('Save changes'));
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(sentData()['description'], '<p>Line one</p><p>Line two</p>');
    await done(t);
  });

  testWidgets('the Add button and Edit follow the permissions', (t) async {
    server = _Server();
    await show(t, const ContestsScreen(), user);
    expect(find.byTooltip('Add contest'), findsOneWidget);
    await done(t);
    server = _Server()..formAdd = false;
    await show(t, const ContestsScreen(), user);
    expect(find.byTooltip('Add contest'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.byTooltip('Edit contest'), findsOneWidget);
    await done(t);
    server = _Server()..edit = false;
    await show(t, const ContestDetailScreen(id: 1), user);
    expect(find.byTooltip('Edit contest'), findsNothing);
    await done(t);
  });

  testWidgets(
    'edit: schedule, materials and sections are not resent unless opened',
    (t) async {
      server = _Server();
      await show(t, const ContestFormScreen(id: 1), user);
      expect(find.text('1 set'), findsOneWidget);
      expect(find.text('1 added'), findsNWidgets(2));
      await t.ensureVisible(find.text('Save changes'));
      await t.tap(find.text('Save changes'));
      await _run(t);
      final d = sentData();
      expect(d.containsKey('schedule_windows'), isFalse);
      expect(d.containsKey('reading_materials'), isFalse);
      expect(d.containsKey('page_sections'), isFalse);
      await done(t);
    },
  );

  testWidgets('page sections: add a text section and save keeps the old one', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestFormScreen(id: 1), user);
    await tapText(t, 'Page sections');
    expect(find.text('Section 1'), findsOneWidget);
    await t.tap(find.text('Add section'));
    await _run(t, 300);
    await t.tap(find.text('Done'));
    await _run(t, 300);
    expect(find.text('Section 2 needs a heading.'), findsOneWidget);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(fields.evaluate().length - 2), 'Rules');
    await t.enterText(fields.at(fields.evaluate().length - 1), 'Be on time');
    await t.tap(find.text('Done'));
    await _run(t, 400);
    await t.ensureVisible(find.text('Save changes'));
    await t.tap(find.text('Save changes'));
    await _run(t);
    final secs = sentData()['page_sections'] as List;
    expect(secs.length, 2);
    expect((secs[0] as Map)['heading'], 'Prizes');
    expect((secs[0] as Map)['body'], '<p>Gold</p>');
    expect((secs[1] as Map)['heading'], 'Rules');
    expect((secs[1] as Map)['body'], '<p>Be on time</p>');
    await done(t);
  });

  testWidgets('materials and schedule rows are checked before they are kept', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestFormScreen(id: 1), user);
    await tapText(t, 'Reading materials');
    await t.tap(find.text('Add material'));
    await _run(t, 300);
    await t.tap(find.text('Done'));
    await _run(t, 300);
    expect(find.text('Material 2 needs a title.'), findsOneWidget);
    await t.binding.handlePopRoute();
    await _run(t, 600);
    await tapText(t, 'Schedule windows');
    await t.scrollUntilVisible(
      find.text('Add window'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('Add window'));
    await _run(t, 300);
    await t.tap(find.text('Done'));
    await _run(t, 300);
    expect(find.text('Window 2 needs a country.'), findsOneWidget);
    await done(t);
  });
}
