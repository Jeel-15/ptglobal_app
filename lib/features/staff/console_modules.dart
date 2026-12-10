import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/session/auth_models.dart';
import 'art_inquiries/art_inquiries_screen.dart';
import 'assessment_types/assessment_types_screen.dart';
import 'assessments/assessments_screen.dart';
import 'blog_posts/blog_posts_screen.dart';
import 'book_categories/book_categories_screen.dart';
import 'books/books_screen.dart';
import 'campus_profile/campus_profile_screen.dart';
import 'campuses/campus_detail_screen.dart';
import 'campuses/campuses_data.dart';
import 'campuses/campuses_screen.dart';
import 'certificate_templates/certificate_templates_screen.dart';
import 'contact_inquiries/contact_inquiries_screen.dart';
import 'contest_categories/contest_categories_screen.dart';
import 'contest_faqs/contest_faqs_screen.dart';
import 'contests/contests_screen.dart';
import 'email_templates/email_templates_screen.dart';
import 'events/events_screen.dart';
import 'masters/masters_data.dart';
import 'masters/masters_screen.dart';
import 'page_heroes/page_heroes_screen.dart';
import 'question_bank/question_bank_screen.dart';
import 'quiz_levels/quiz_levels_screen.dart';
import 'roles/roles_screen.dart';
import 'staff/staff_screen.dart';
import 'students/students_screen.dart';
import 'testimonials/testimonials_screen.dart';

/// One page of the website's admin console, as the app has it. A module shows
/// only for a person who has its [permission], exactly like the admin menu.
///
/// Adding a module = adding a line here; nothing else decides who sees what.
class ConsoleModule {
  const ConsoleModule({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.group,
    required this.permission,
    required this.open,
    this.orPermissions = const {},
    this.abilities = const {},
    this.noun = '',
    this.viewText = '',
  });

  /// Matches the module name in docs/mobile-app/22-ADMIN-ROUTE-MAP.csv.
  final String id;
  final String label;
  final String subtitle;
  final IconData icon;

  /// The heading it sits under in the website's sidebar.
  final String group;
  final String permission;

  /// Other permissions that also open it (a menu of many pages, like Masters).
  final Set<String> orPermissions;
  final void Function(BuildContext context) open;

  /// What each permission lets the person do here, in a word ("add",
  /// "approve"); the menu line is built from the ones this person has, so a
  /// view-only role is not told it can "add, approve and import".
  final Map<String, String> abilities;
  final String noun;
  final String viewText;

  /// The menu line for this person.
  String subtitleFor(AuthUser? user) {
    if (abilities.isEmpty || user == null) return subtitle;
    final verbs = [
      for (final e in abilities.entries)
        if (user.can(e.key)) e.value,
    ];
    if (verbs.isEmpty) return viewText;
    final list = verbs.length == 1
        ? verbs.first
        : '${verbs.sublist(0, verbs.length - 1).join(', ')} and ${verbs.last}';
    final text = '$list $noun';
    return text[0].toUpperCase() + text.substring(1);
  }
}

final consoleModules = <ConsoleModule>[
  ConsoleModule(
    id: 'Students',
    group: 'People',
    label: 'Students',
    subtitle: 'Add, approve, verify and import',
    abilities: const {
      'student.add': 'add',
      'student.edit': 'edit',
      'student.approve': 'approve',
      'student.reject': 'reject',
      'student.import': 'import',
    },
    noun: 'students',
    viewText: 'See your students',
    icon: Icons.groups_rounded,
    permission: 'student.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const StudentsScreen())),
  ),
  ConsoleModule(
    id: 'Staff',
    group: 'People',
    label: 'Staff',
    subtitle: 'Teachers and campus staff',
    abilities: const {
      'staff.add': 'add',
      'staff.edit': 'edit',
      'staff.delete': 'remove',
      'staff.assign': 'set permissions for',
    },
    noun: 'staff',
    viewText: 'See teachers and campus staff',
    icon: Icons.badge_rounded,
    permission: 'staff.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const StaffScreen())),
  ),
  ConsoleModule(
    id: 'Campus roles',
    group: 'People',
    label: 'Campus roles',
    subtitle: 'Roles, permissions and form fields',
    abilities: const {
      'campus_role.add': 'add',
      'campus_role.edit': 'edit',
      'campus_role.delete': 'delete',
    },
    noun: 'roles',
    viewText: 'See roles and their permissions',
    icon: Icons.admin_panel_settings_rounded,
    permission: 'campus_role.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const RolesScreen())),
  ),
  ConsoleModule(
    id: 'Campus profile',
    group: 'Campus',
    label: 'Campus profile',
    subtitle: 'Details and certificate images',
    icon: Icons.apartment_rounded,
    permission: 'campus_profile.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const CampusProfileScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Schools',
    group: 'Campus',
    label: 'Schools',
    subtitle: 'Your school and its details',
    icon: Icons.school_rounded,
    permission: 'school.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => campusPage('school', _signedInUser(c)),
      ),
    ),
  ),
  ConsoleModule(
    id: 'Colleges',
    group: 'Campus',
    label: 'Colleges',
    subtitle: 'Your college and its details',
    icon: Icons.account_balance_rounded,
    permission: 'college.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => campusPage('college', _signedInUser(c)),
      ),
    ),
  ),
  ConsoleModule(
    id: 'Contests',
    group: 'Contests',
    label: 'Contests',
    subtitle: 'Quizzes, essays and art contests',
    icon: Icons.emoji_events_rounded,
    permission: 'contest.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const ContestsScreen())),
  ),
  ConsoleModule(
    id: 'Question bank',
    group: 'Contests',
    label: 'Question bank',
    subtitle: 'All questions, answers and analytics',
    icon: Icons.help_center_rounded,
    permission: 'question.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const QuestionBankScreen())),
  ),
  ConsoleModule(
    id: 'Quiz levels',
    group: 'Contests',
    label: 'Quiz levels',
    subtitle: 'Pass marks and certificates per level',
    icon: Icons.stairs_rounded,
    permission: 'quiz_level.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const QuizLevelsScreen())),
  ),
  ConsoleModule(
    id: 'Contest categories',
    group: 'Contests',
    label: 'Contest categories',
    subtitle: 'Who may enter: school grades, degree levels',
    icon: Icons.category_rounded,
    permission: 'contest_category.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const ContestCategoriesScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Contest FAQ',
    group: 'Contests',
    label: 'Contest FAQ',
    subtitle: 'Questions shown on every contest of a type',
    icon: Icons.help_outline_rounded,
    permission: 'contest.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const ContestFaqsScreen())),
  ),
  ConsoleModule(
    id: 'Certificate templates',
    group: 'Contests',
    label: 'Certificate templates',
    subtitle: 'Paper, background and default for certificates',
    icon: Icons.workspace_premium_rounded,
    permission: 'certificate_template.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => const CertificateTemplatesScreen(),
      ),
    ),
  ),
  ConsoleModule(
    id: 'Blog posts',
    group: 'Website',
    label: 'Blog posts',
    subtitle: 'Posts, and stories sent by educators',
    icon: Icons.article_rounded,
    permission: 'blog_post.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const BlogPostsScreen())),
  ),
  ConsoleModule(
    id: 'Events',
    group: 'Website',
    label: 'Events',
    subtitle: 'Events, registrations and attendance',
    icon: Icons.event_rounded,
    permission: 'event.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const EventsScreen())),
  ),
  ConsoleModule(
    id: 'Books',
    group: 'Website',
    label: 'Books',
    subtitle: 'Books, PDFs and who bought them',
    icon: Icons.menu_book_rounded,
    permission: 'book.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const BooksScreen())),
  ),
  ConsoleModule(
    id: 'Book categories',
    group: 'Website',
    label: 'Book categories',
    subtitle: 'Groups the books are filed under',
    icon: Icons.collections_bookmark_rounded,
    permission: 'book_category.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const BookCategoriesScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Page heroes',
    group: 'Website',
    label: 'Page heroes',
    subtitle: 'Banner and heading at the top of each page',
    icon: Icons.view_carousel_rounded,
    permission: 'page_hero.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const PageHeroesScreen())),
  ),
  ConsoleModule(
    id: 'Email templates',
    group: 'Website',
    label: 'Email templates',
    subtitle: 'The mail sent for each event',
    icon: Icons.mail_rounded,
    permission: 'email_template.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const EmailTemplatesScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Contact inquiries',
    group: 'Website',
    label: 'Contact inquiries',
    subtitle: 'Messages from the Contact page',
    icon: Icons.mark_email_unread_rounded,
    permission: 'contact_inquiry.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const ContactInquiriesScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Art inquiries',
    group: 'Contests',
    label: 'Art inquiries',
    subtitle: 'People who asked to buy a painting',
    icon: Icons.palette_rounded,
    permission: 'contest.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const ArtInquiriesScreen())),
  ),
  ConsoleModule(
    id: 'Assessments',
    group: 'Assessments',
    label: 'Assessments',
    subtitle: 'Tests, their chapters and questions',
    icon: Icons.fact_check_rounded,
    permission: 'assessment.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const AssessmentsScreen())),
  ),
  ConsoleModule(
    id: 'Assessment types',
    group: 'Assessments',
    label: 'Assessment types',
    subtitle: 'Chapter test, monthly test and other kinds',
    icon: Icons.category_rounded,
    permission: 'assessment_type.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const AssessmentTypesScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Masters',
    group: 'Masters',
    label: 'Masters',
    subtitle: 'Boards, classes, subjects, locations and more (view)',
    icon: Icons.list_alt_rounded,
    permission: 'board.view',
    orPermissions: masterViewPermissions,
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const MastersScreen())),
  ),
  ConsoleModule(
    id: 'Testimonials',
    group: 'Website',
    label: 'Testimonials',
    subtitle: 'Quotes and videos shown on the website',
    icon: Icons.format_quote_rounded,
    permission: 'testimonial.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const TestimonialsScreen())),
  ),
];

AuthUser? _signedInUser(BuildContext c) =>
    ProviderScope.containerOf(c).read(sessionProvider).user;

/// A person who works for exactly one school (or college) opens that campus
/// straight away; a list of one row with four tabs would only be in the way.
Widget campusPage(CampusKind kind, AuthUser? user) {
  final ids = kind == 'school' ? user?.schoolIds : user?.collegeIds;
  if (ids != null && ids.length == 1) {
    return CampusDetailScreen(kind: kind, id: ids.first);
  }
  return CampusesScreen(kind: kind);
}

/// What the phone app is for: the work of school and college roles on their own
/// campus. Contests and everything that runs the website (blog, events, books,
/// masters, assessments, question bank, inquiries ...) is Super Admin and
/// Developer work and stays on the website, whatever a role's permissions say.
/// The other modules below are kept in the code but never shown.
const appModuleIds = {
  'Students',
  'Staff',
  'Campus roles',
  'Campus profile',
  'Schools',
  'Colleges',
};

/// Every module this person's permissions would open, shown or not.
List<ConsoleModule> permittedModules(AuthUser? user) => [
  for (final m in consoleModules)
    if ((user?.can(m.permission) ?? false) ||
        m.orPermissions.any((p) => user?.can(p) ?? false))
      m,
];

/// The modules the app shows: the fixed list above, each only when the role's
/// permission opens it.
List<ConsoleModule> modulesFor(AuthUser? user) => [
  for (final m in permittedModules(user))
    if (appModuleIds.contains(m.id) && _belongsHere(m.id, user)) m,
];

/// A college person does not need a "Schools" page and a school person does not
/// need "Colleges": it would only open an empty list. When the server has not
/// said which campus the person works for, both stay.
bool _belongsHere(String id, AuthUser? user) {
  if (user == null) return true;
  final school = user.schoolIds.isNotEmpty;
  final college = user.collegeIds.isNotEmpty;
  if (id == 'Schools') return school || !college;
  if (id == 'Colleges') return college || !school;
  return true;
}
