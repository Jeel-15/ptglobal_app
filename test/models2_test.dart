// Cart, assessment, certificate and passport models read the server's answer.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/assessments/assessment_models.dart';
import 'package:ptglobal_app/features/cart/cart_models.dart';
import 'package:ptglobal_app/features/certificates/certificate_data.dart';
import 'package:ptglobal_app/features/profile/passport_data.dart';
import 'package:ptglobal_app/features/staff/staff_data.dart';

void main() {
  test('cart: lines, totals, gateways and a blocked line', () {
    final c = Cart.fromJson({
      'lines': [
        {
          'id': 5,
          'status': 'ok',
          'price_label': 'INR 100',
          'contest': {'uuid': 'u', 'name': 'Quiz', 'type': 'Quiz'},
          'categories': [
            {'id': 1, 'name': 'A'},
            {'id': 2, 'name': 'B'},
          ],
          'category_id': 2,
        },
        {
          'id': 6,
          'status': 'closed',
          'message': 'Closed',
          'contest': {'name': 'Old'},
        },
      ],
      'totals': {'total_label': 'INR 118'},
      'checkout': {'ready': true, 'payable': true},
      'payment': {
        'default': 'razorpay',
        'sandbox': true,
        'gateways': [
          {'code': 'razorpay', 'label': 'Razorpay'},
        ],
      },
      'billing': {'name': 'Asha', 'city': null},
    });
    expect(c.count, 2);
    expect(c.lines.first.categories.length, 2);
    expect(c.lines.first.categoryId, 2);
    expect(c.lines[1].ok, isFalse);
    expect(c.total, 'INR 118');
    expect(c.payable && c.ready && c.sandbox, isTrue);
    expect(c.gateways.single.code, 'razorpay');
    expect(c.billing, {'name': 'Asha'});
    expect(Cart.fromJson({}).count, 0);
    final o = CartOrder.fromJson({
      'paid': 1,
      'lines': [
        {'name': 'Quiz', 'contest_uuid': 'u', 'pending': false},
      ],
    });
    expect(o.paid, isTrue);
    expect(o.lines.single.contestUuid, 'u');
  });

  test('assessment: start label, history and a health report', () {
    final d = AssessmentDetail.fromJson({
      'title': 'T',
      'eligible': true,
      'history': [
        {'uuid': 'a', 'number': 1, 'passed': true, 'percent': 62.5},
      ],
      'pass_percentage': '40',
    });
    expect(d.startLabel, 'Try again');
    expect(d.history.single.passed, isTrue);
    expect(trimNum(d.history.single.percent), '62.5');
    expect(trimNum(45.0), '45');
    expect(trimNum(null), '—');
    expect(
      AssessmentDetail.fromJson({
        'open_attempt': {'timed': true},
      }).startLabel,
      'Resume',
    );

    final r = AssessmentResult.fromJson({
      'attempt': {'number': 2, 'percent': 80, 'passed': false},
      'certificate': {'uuid': 'c'},
      'health': {
        'health_label': '72',
        'grade': 'B',
        'rank': 3,
        'cohort_size': 10,
        'chapters': [
          {'name': 'Ch1', 'accuracy_label': '80%', 'band': 'Good'},
        ],
        'trend': [
          {'title': 'A', 'current': false},
          {'title': 'B', 'current': true},
        ],
        'gaps': [
          {'text': 'Revise fractions'},
        ],
        'next': {'uuid': 'n', 'title': 'Next', 'type': 'Mock'},
      },
    });
    expect(r.certificateUuid, 'c');
    expect(r.passed, isFalse);
    final h = r.health!;
    expect(h.summary.first, ('Health score', '72'));
    expect(h.summary[3], ('Rank', '3 of 10'));
    expect(h.tables.single.title, 'Chapters');
    expect(h.trend.length, 2);
    expect(h.gaps, ['Revise fractions']);
    expect(h.next?.type, 'Mock');
    expect(AssessmentResult.fromJson({}).health, isNull);
  });

  test(
    'certificate: rows only for what exists; ranks hidden without result',
    () {
      final c = CertificateRecord.fromJson({
        'certificate': {'short_code': 'ABC123', 'type': 'participation'},
        'sheet': {
          'student_name': 'Asha',
          'contest_name': 'Quiz',
          'marks': '8.0',
          'max_marks': '10',
          'percent': '80.0',
          'show_result': true,
          'rank_national': 4,
        },
      });
      expect(c.scoreRows, [('Marks', '8 / 10'), ('Score', '80%')]);
      expect(c.rankRows, [('National rank', '#4')]);
      expect(c.detailRows, [('Certificate code', 'ABC123')]);
      final hidden = CertificateRecord.fromJson({
        'sheet': {'marks': '8', 'max_marks': '10', 'rank_state': 1},
      });
      expect(hidden.scoreRows, isEmpty);
      expect(hidden.rankRows, isEmpty);
      expect(hidden.heading, 'Certificate');
    },
  );

  test('passport: empty answer is an empty passport', () {
    final p = Passport.fromJson({
      'level': 'Explorer',
      'streak': '3',
      'ranks': [
        {'scope': 'India', 'rank': 2, 'of': 9},
      ],
    });
    expect(p.streak, 3);
    expect(p.ranks.single.label, 'rank 2 of 9');
    expect(Passport.fromJson({}).badges, isEmpty);
  });

  test('staff: bare class numbers read as "Class 6"', () {
    final p = StaffProfile.fromJson({
      'user': {'id': 1, 'name': 'T'},
      'teaching_scope': {
        'grade_labels': ['6', 'Class 7'],
      },
      'campuses': [
        {
          'type': 'school',
          'name': 'S',
          'department': 'Maths',
          'role': 'Teacher',
        },
      ],
    });
    expect(p.scopeLabels, ['Class 6', 'Class 7']);
    expect(p.campusLine, 'S');
    expect(p.campuses.single.line, 'Maths · Teacher');
  });
}
