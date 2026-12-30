import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'academic_structure/academic_structure_screen.dart';
import 'academic_structure/academic_programme_manager_screen.dart';
import 'academic_structure/academic_faculty_department_manager_screen.dart';
import 'academic_structure/academic_admission_criteria_manager_screen.dart';
import 'academic_structure/bulk_normalized_academic_import_screen.dart';
import 'app_settings/admin_app_settings_screen.dart';
import 'audit_log/audit_log_screen.dart';
import 'cbt/cbt_control_center_screen.dart';
import 'notifications/admin_notifications_screen.dart';
import 'creator_profile/creator_profile_management_screen.dart';
import 'exam_prep/subject_manager_screen.dart';
import 'exam_prep/jamb_question_bank_screen.dart';
import 'exam_prep/jamb_mock_exam_bank_screen.dart';
import 'exam_prep/bulk_jamb_syllabus_upload_screen.dart';
import 'learning_materials/admin_learning_materials_screen.dart';
import 'education_news/education_news_sources_screen.dart';
import 'education_news/education_news_review_screen.dart';
import 'education_news/university_source_coverage_screen.dart';
import 'moderation/moderation_screen.dart';
import 'support/support_inbox_screen.dart';
import 'users/admin_users_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _search = TextEditingController();
  final Set<String> _expanded = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  List<_AdminGroup> get _groups => [
    _AdminGroup(
      title: 'Academic data',
      description: 'Universities, academic structure and admission requirements.',
      icon: Icons.account_balance_rounded,
      tools: [
        _AdminTool('University catalogue', 'Manage institutions and bulk catalogue imports', Icons.account_balance_rounded, () => _open(const AcademicStructureScreen()), ['university', 'institution', 'import']),
        _AdminTool('Faculties & departments', 'Create and maintain faculties and departments', Icons.account_tree_rounded, () => _open(const AcademicFacultyDepartmentManagerScreen()), ['faculty', 'department', 'academic']),
        _AdminTool('Programmes', 'Manage courses, qualifications and programme details', Icons.school_rounded, () => _open(const AcademicProgrammeManagerScreen()), ['course', 'degree']),
        _AdminTool('Admission requirements', 'Manage cut-offs, screening and entry criteria', Icons.fact_check_rounded, () => _open(const AcademicAdmissionCriteriaManagerScreen()), ['jamb', 'utme', 'admission']),
        _AdminTool('Bulk academic import', 'Import structured academic records in batches', Icons.cloud_upload_rounded, () => _open(const BulkNormalizedAcademicImportScreen()), ['upload', 'csv', 'json']),
      ],
    ),
    _AdminGroup(
      title: 'Learning & examinations',
      description: 'Learning resources, subjects, questions and CBT operations.',
      icon: Icons.menu_book_rounded,
      tools: [
        _AdminTool('Learning materials', 'Create and organise lessons and resources', Icons.folder_copy_rounded, () => _open(const AdminLearningMaterialsScreen()), ['lessons', 'content', 'materials']),
        _AdminTool('CBT control centre', 'Manage exams, questions, attempts and settings', Icons.quiz_rounded, () => _open(const CbtControlCenterScreen()), ['exam', 'question', 'test']),
        _AdminTool('JAMB question bank', 'Create JAMB question sets, select subject and year, and bulk-upload questions', Icons.quiz_rounded, () => _open(const JambQuestionBankScreen()), ['jamb', 'utme', 'question', 'past questions', 'bulk upload']),
        _AdminTool('JAMB mock exam bank', 'Create separate mock papers and bulk-upload mock questions', Icons.assignment_turned_in_rounded, () => _open(const JambMockExamBankScreen()), ['jamb', 'mock', 'paper', 'bulk upload']),
        _AdminTool('JAMB syllabus upload', 'Bulk-import syllabus topics and content into student subject syllabus pages', Icons.menu_book_rounded, () => _open(const BulkJambSyllabusUploadScreen()), ['jamb', 'syllabus', 'curriculum', 'bulk upload']),
        _AdminTool('WAEC syllabus upload', 'Bulk-import WAEC syllabus topics into student subject syllabus pages', Icons.menu_book_rounded, () => _open(const BulkJambSyllabusUploadScreen(categoryId: 'waec', categoryLabel: 'WAEC')), ['waec', 'syllabus', 'curriculum', 'bulk upload']),
        _AdminTool('NECO syllabus upload', 'Bulk-import NECO syllabus topics into student subject syllabus pages', Icons.menu_book_rounded, () => _open(const BulkJambSyllabusUploadScreen(categoryId: 'neco', categoryLabel: 'NECO')), ['neco', 'syllabus', 'curriculum', 'bulk upload']),
        _AdminTool('Post-UTME syllabus upload', 'Bulk-import Post-UTME syllabus topics into student subject syllabus pages', Icons.menu_book_rounded, () => _open(const BulkJambSyllabusUploadScreen(categoryId: 'postUtme', categoryLabel: 'Post-UTME')), ['postutme', 'syllabus', 'curriculum', 'bulk upload']),
        _AdminTool('JAMB subjects', 'Manage the JAMB subject catalogue', Icons.assignment_rounded, () => _open(const SubjectManagerScreen(categoryId: 'jamb', categoryLabel: 'JAMB')), ['subject']),
        _AdminTool('WAEC subjects', 'Manage the WAEC subject catalogue', Icons.menu_book_rounded, () => _open(const SubjectManagerScreen(categoryId: 'waec', categoryLabel: 'WAEC')), ['subject']),
        _AdminTool('NECO subjects', 'Manage the NECO subject catalogue', Icons.edit_document, () => _open(const SubjectManagerScreen(categoryId: 'neco', categoryLabel: 'NECO')), ['subject']),
      ],
    ),
    _AdminGroup(
      title: 'News & community',
      description: 'Review education news, source coverage and community reports.',
      icon: Icons.forum_outlined,
      tools: [
        _AdminTool('News review', 'Verify, publish or reject submitted news', Icons.fact_check_outlined, () => _open(const EducationNewsReviewScreen()), ['education news', 'publish']),
        _AdminTool('News sources', 'Manage trusted publishers and information sources', Icons.newspaper_rounded, () => _open(const EducationNewsSourcesScreen()), ['publisher']),
        _AdminTool('University information coverage', 'Track official and alternative university sources', Icons.hub_rounded, () => _open(const UniversitySourceCoverageScreen()), ['website', 'university']),
        _AdminTool('Moderation & reports', 'Review reported posts and comments', Icons.flag_rounded, () => _open(const ModerationScreen()), ['community', 'flagged', 'reports']),
      ],
    ),
    _AdminGroup(
      title: 'People & operations',
      description: 'Accounts, support requests, announcements and profile content.',
      icon: Icons.people_alt_outlined,
      tools: [
        _AdminTool('Users & roles', 'Manage accounts and access permissions', Icons.manage_accounts_rounded, () => _open(const AdminUsersScreen()), ['accounts', 'permissions']),
        _AdminTool('Support inbox', 'Handle feedback and support requests', Icons.support_agent_rounded, () => _open(const SupportInboxScreen()), ['help', 'feedback']),
        _AdminTool('Notifications', 'Send announcements and platform updates', Icons.notifications_active_outlined, () => _open(const AdminNotificationsScreen()), ['messages', 'announcements']),
        _AdminTool('Creator profile', 'Manage biography, skills and portfolio details', Icons.badge_rounded, () => _open(const CreatorProfileManagementScreen()), ['owner', 'about', 'projects']),
      ],
    ),
    _AdminGroup(
      title: 'Platform settings',
      description: 'Configure branding, banners, features and review admin activity.',
      icon: Icons.tune_rounded,
      tools: [
        _AdminTool('App settings', 'Manage branding, banners, feature access and uploads', Icons.settings_rounded, () => _open(const AdminAppSettingsScreen()), ['configuration', 'branding']),
        _AdminTool('Audit log', 'Review administrator actions and change history', Icons.receipt_long_rounded, () => _open(const AuditLogScreen()), ['history', 'activity', 'security']),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final groups = _groups;
    final filtered = groups.map((group) {
      final tools = group.tools.where((tool) =>
        query.isEmpty ||
        tool.title.toLowerCase().contains(query) ||
        tool.description.toLowerCase().contains(query) ||
        tool.keywords.any((word) => word.contains(query)),
      ).toList();
      return _AdminGroup(
        title: group.title,
        description: group.description,
        icon: group.icon,
        tools: tools,
      );
    }).where((group) => group.tools.isNotEmpty).toList();
    final count = filtered.fold<int>(0, (total, group) => total + group.tools.length);

    return Scaffold(
      appBar: AppBar(title: const Text('Admin workspace')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Text('Manage Lenora', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text(
                  'Choose a work area below. Each area contains the tools for that task.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search by task or tool name',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty ? null : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () { _search.clear(); setState(() {}); },
                      icon: const Icon(Icons.close_rounded),
                    ),
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('$count tools', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.textSecondary)),
                    const Spacer(),
                    if (query.isEmpty)
                      TextButton(
                        onPressed: () => setState(() {
                          if (_expanded.length == groups.length) {
                            _expanded.clear();
                          } else {
                            _expanded.addAll(groups.map((group) => group.title));
                          }
                        }),
                        child: Text(_expanded.length == groups.length ? 'Collapse all' : 'Expand all'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                for (final group in filtered)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      key: PageStorageKey<String>('admin-group-${group.title}'),
                      initiallyExpanded: query.isNotEmpty || _expanded.contains(group.title),
                      onExpansionChanged: (expanded) => setState(() {
                        if (expanded) {
                          _expanded.add(group.title);
                        } else {
                          _expanded.remove(group.title);
                        }
                      }),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.accentGreen.withOpacity(.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(group.icon, color: AppColors.accentGreen, size: 21),
                      ),
                      title: Text(group.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(group.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: _ToolCount(count: group.tools.length),
                      children: [
                        const Divider(height: 1),
                        for (var i = 0; i < group.tools.length; i++) ...[
                          _AdminToolTile(tool: group.tools[i]),
                          if (i != group.tools.length - 1) const Divider(height: 1, indent: 68),
                        ],
                      ],
                    ),
                  ),
                if (count == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(
                      children: [
                        const Icon(Icons.search_off_rounded, size: 42),
                        const SizedBox(height: 10),
                        const Text('No matching admin tools'),
                        TextButton(
                          onPressed: () { _search.clear(); setState(() {}); },
                          child: const Text('Clear search'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminGroup {
  final String title;
  final String description;
  final IconData icon;
  final List<_AdminTool> tools;

  const _AdminGroup({required this.title, required this.description, required this.icon, required this.tools});
}

class _AdminTool {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;
  final List<String> keywords;

  const _AdminTool(this.title, this.description, this.icon, this.onTap, this.keywords);
}

class _ToolCount extends StatelessWidget {
  final int count;
  const _ToolCount({required this.count});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.accentGreen.withOpacity(.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text('$count', style: TextStyle(color: AppColors.accentGreen, fontWeight: FontWeight.w700)),
  );
}

class _AdminToolTile extends StatelessWidget {
  final _AdminTool tool;
  const _AdminToolTile({required this.tool});

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: tool.onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: AppColors.accentGreen.withOpacity(.10),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(tool.icon, color: AppColors.accentGreen, size: 20),
    ),
    title: Text(tool.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: Text(tool.description, maxLines: 2, overflow: TextOverflow.ellipsis),
    trailing: const Icon(Icons.chevron_right_rounded),
  );
}
