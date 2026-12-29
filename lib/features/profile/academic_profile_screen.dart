import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/enums/institution_type.dart';
import '../../core/enums/user_role.dart';
import '../../core/utils/result.dart';
import '../../models/user_model.dart';
import '../../repositories/user_repository.dart';
import '../../services/firebase/auth_service.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Student academic selectors read only from the normalized, published
/// Supabase catalogue. Every selection cascades from its actual parent.
class AcademicProfileScreen extends StatefulWidget {
  final bool initialSetup;
  const AcademicProfileScreen({super.key, this.initialSetup = false});

  @override
  State<AcademicProfileScreen> createState() => _AcademicProfileScreenState();
}

class _AcademicProfileScreenState extends State<AcademicProfileScreen> {
  final UserRepository _userRepository = UserRepository();
  final SupabaseClient _client = Supabase.instance.client;
  UserModel? _user;
  bool _loading = true;
  bool _saving = false;
  String? _educationStage;
  final Set<String> _examTracks = <String>{};
  static const Map<String, String> _availableExams = {
    'WAEC': 'WAEC', 'NECO': 'NECO', 'JAMB': 'JAMB / UTME',
    'NABTEB': 'NABTEB', 'IJMB': 'IJMB', 'JUPEB': 'JUPEB',
    'POST_UTME': 'Post-UTME',
  };
  InstitutionType? _institutionType;
  String? _institutionId;
  String? _facultyId;
  String? _departmentId;
  String? _programmeId;
  String? _levelId;
  String? _semesterId;
  final _programmeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final result = await _userRepository.getById(uid);
    if (!mounted) return;
    final user = switch (result) {
      Success(data: final data) => data,
      Failure() => null,
    };
    setState(() {
      _user = user;
      _educationStage = user?.educationStage;
      _examTracks
        ..clear()
        ..addAll((user?.preferences['examTracks'] as List?)
            ?.map((v) => v.toString()) ??
            (user?.examTrack == null ? const <String>[] : [user!.examTrack!]));
      _institutionType = user?.institutionType == null
          ? null
          : InstitutionType.fromId(user!.institutionType!);
      _institutionId = user?.institutionId;
      _facultyId = user?.facultyId;
      _departmentId = user?.departmentId;
      _levelId = user?.levelId;
      _semesterId = user?.semesterId;
      _programmeController.text = user?.programme ?? '';
      _loading = false;
    });
  }

  String _databaseInstitutionType(InstitutionType type) => switch (type) {
    InstitutionType.university => 'university',
    InstitutionType.polytechnic => 'polytechnic',
    InstitutionType.collegeOfEducation => 'college',
    InstitutionType.secondarySchool => 'other',
    InstitutionType.trainingCenter => 'other',
  };

  Stream<List<Map<String, dynamic>>> _catalogue(
    String table, {
    String? parentColumn,
    String? parentId,
    String labelColumn = 'name',
    String? institutionType,
  }) {
    return _client.from(table).stream(primaryKey: ['id']).map((items) {
      final filtered = items.where((row) {
        if (row['published'] != true) return false;
        if (parentColumn != null && parentId != null &&
            row[parentColumn]?.toString() != parentId) return false;
        if (table == 'academic_institutions') {
          if (row['verification_status'] != 'verified') return false;
          if (row['institution_type'] != (institutionType ?? 'university')) return false;
        }
        return true;
      }).toList();
      filtered.sort((a, b) => (a[labelColumn] ?? '').toString()
          .compareTo((b[labelColumn] ?? '').toString()));
      return filtered;
    });
  }

  Widget _catalogueDropdown({
    required String table,
    required String label,
    required String? selectedId,
    required ValueChanged<Map<String, dynamic>?> onChanged,
    String? parentColumn,
    String? parentId,
    String labelColumn = 'name',
    String? institutionType,
    String? hint,
  }) {
    if (parentColumn != null && parentId == null) return const SizedBox.shrink();
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _catalogue(table, parentColumn: parentColumn, parentId: parentId,
          labelColumn: labelColumn, institutionType: institutionType),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('$label could not be loaded. Check your connection.',
                style: const TextStyle(color: AppColors.error)),
          );
        }
        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        final validId = rows.any((row) => row['id'].toString() == selectedId)
            ? selectedId : null;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: DropdownButtonFormField<String>(
            value: validId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: label,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            hint: Text(hint ?? 'Select $label'),
            items: rows.map((row) => DropdownMenuItem<String>(
              value: row['id'].toString(),
              child: Text((row[labelColumn] ?? '').toString(),
                  overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: snapshot.connectionState == ConnectionState.waiting
                ? null
                : (id) => onChanged(id == null ? null :
                    rows.firstWhere((row) => row['id'].toString() == id)),
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    final user = _user;
    if (user == null) return;
    if (_educationStage == null) {
      AppSnackbar.error(context, 'Choose your education pathway first.');
      return;
    }
    if (_educationStage == 'prevarsity' && _examTracks.isEmpty) {
      AppSnackbar.error(context, 'Choose at least one examination.');
      return;
    }
    setState(() => _saving = true);
    final updated = UserModel(
      uid: user.uid, fullName: user.fullName, email: user.email,
      photoUrl: user.photoUrl, school: user.school, course: user.course,
      createdAt: user.createdAt,
      roles: user.roles.isEmpty ? const {UserRole.student} : user.roles,
      institutionId: _educationStage == 'university' ? _institutionId : null,
      facultyId: _educationStage == 'university' ? _facultyId : null,
      departmentId: _educationStage == 'university' ? _departmentId : null,
      levelId: _educationStage == 'university' ? _levelId : null,
      institutionType: _educationStage == 'university' ? _institutionType?.id : null,
      semesterId: _educationStage == 'university' ? _semesterId : null,
      programme: _educationStage == 'university' && _programmeController.text.trim().isNotEmpty
          ? _programmeController.text.trim() : null,
      educationStage: _educationStage,
      examTrack: _educationStage == 'prevarsity'
          ? _availableExams.keys.firstWhere(_examTracks.contains) : null,
      isPremium: user.isPremium,
      preferences: {
        ...user.preferences,
        'examTracks': _educationStage == 'prevarsity'
            ? _availableExams.keys.where(_examTracks.contains).toList()
            : <String>[],
      },
      notificationSettings: user.notificationSettings,
      isVerified: user.isVerified, isSuspended: user.isSuspended,
      updatedAt: DateTime.now(),
    );
    final result = await _userRepository.saveAcademicProfile(updated);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Success():
        AppSnackbar.success(context, widget.initialSetup
            ? 'Your learning pathway is ready.' : 'Academic profile updated.');
        if (widget.initialSetup) {
          Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
        } else {
          Navigator.pop(context);
        }
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  @override
  void dispose() {
    _programmeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ??
        AppColors.textSecondary;
    return Scaffold(
      appBar: AppBar(title: const Text('Academic Profile')),
      body: _loading ? const LoadingView() : SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text('Your selections personalize learning materials, examinations and academic updates.',
                style: AppTextStyles.bodySmall(bodyColor)),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              value: _educationStage,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Education pathway'),
              hint: const Text('Choose pre-varsity or university'),
              items: const [
                DropdownMenuItem(value: 'prevarsity', child: Text('Pre-varsity')),
                DropdownMenuItem(value: 'university', child: Text('University / Tertiary')),
              ],
              onChanged: (value) => setState(() {
                _educationStage = value;
                if (value == 'prevarsity') {
                  _institutionType = null; _institutionId = null;
                  _facultyId = null; _departmentId = null;
                  _programmeId = null; _levelId = null; _semesterId = null;
                } else {
                  _examTracks.clear();
                }
              }),
            ),
            if (_educationStage == 'prevarsity') ...[
              const SizedBox(height: 16),
              const Text('Examinations you are preparing for'),
              ..._availableExams.entries.map((entry) => CheckboxListTile(
                contentPadding: EdgeInsets.zero, dense: true,
                title: Text(entry.value),
                value: _examTracks.contains(entry.key),
                onChanged: (checked) => setState(() {
                  if (checked == true) { _examTracks.add(entry.key); }
                  else { _examTracks.remove(entry.key); }
                }),
              )),
            ],
            if (_educationStage == 'university') ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<InstitutionType>(
                value: _institutionType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Institution type'),
                items: InstitutionType.values.where((t) =>
                    t == InstitutionType.university ||
                    t == InstitutionType.polytechnic ||
                    t == InstitutionType.collegeOfEducation)
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.label))).toList(),
                onChanged: (type) => setState(() {
                  _institutionType = type; _institutionId = null;
                  _facultyId = null; _departmentId = null;
                  _programmeId = null; _levelId = null; _semesterId = null;
                  _programmeController.clear();
                }),
              ),
              const SizedBox(height: 14),
              if (_institutionType != null)
                _catalogueDropdown(
                  table: 'academic_institutions', label: 'Institution',
                  selectedId: _institutionId,
                  institutionType: _databaseInstitutionType(_institutionType!),
                  onChanged: (row) => setState(() {
                    _institutionId = row?['id']?.toString();
                    _facultyId = null; _departmentId = null;
                    _programmeId = null; _levelId = null; _semesterId = null;
                    _programmeController.clear();
                  }),
                ),
              if (_institutionId != null)
                _catalogueDropdown(
                  table: 'academic_faculties', label: 'Faculty / School',
                  selectedId: _facultyId, parentColumn: 'institution_id',
                  parentId: _institutionId,
                  onChanged: (row) => setState(() {
                    _facultyId = row?['id']?.toString();
                    _departmentId = null; _programmeId = null;
                    _levelId = null; _semesterId = null;
                    _programmeController.clear();
                  }),
                ),
              if (_facultyId != null)
                _catalogueDropdown(
                  table: 'academic_departments', label: 'Department',
                  selectedId: _departmentId, parentColumn: 'faculty_id',
                  parentId: _facultyId,
                  onChanged: (row) => setState(() {
                    _departmentId = row?['id']?.toString();
                    _programmeId = null; _levelId = null; _semesterId = null;
                    _programmeController.clear();
                  }),
                ),
              if (_departmentId != null)
                _catalogueDropdown(
                  table: 'academic_programmes', label: 'Programme / Course of study',
                  selectedId: _programmeId, parentColumn: 'department_id',
                  parentId: _departmentId,
                  onChanged: (row) => setState(() {
                    _programmeId = row?['id']?.toString();
                    _programmeController.text = (row?['name'] ?? '').toString();
                    _levelId = null; _semesterId = null;
                  }),
                ),
              if (_programmeId != null)
                _catalogueDropdown(
                  table: 'academic_programme_levels', label: 'Current level',
                  selectedId: _levelId, parentColumn: 'programme_id',
                  parentId: _programmeId, labelColumn: 'label',
                  onChanged: (row) => setState(() {
                    _levelId = row?['id']?.toString(); _semesterId = null;
                  }),
                ),
              if (_institutionId != null)
                _catalogueDropdown(
                  table: 'academic_terms', label: 'Academic term / semester',
                  selectedId: _semesterId, parentColumn: 'institution_id',
                  parentId: _institutionId, labelColumn: 'name',
                  onChanged: (row) => setState(() => _semesterId = row?['id']?.toString()),
                ),
              if (_institutionId == null)
                const Padding(
                  padding: EdgeInsets.only(top: 4, bottom: 12),
                  child: Text('Choose an institution type and a verified institution to continue.'),
                ),
            ],
            if (_educationStage == 'university' || _educationStage == null) ...[
              const SizedBox(height: 8),
              AppTextField(controller: _programmeController,
                  hintText: 'Programme (optional, if not listed)'),
            ],
            const SizedBox(height: 24),
            PrimaryButton(label: 'Save', isLoading: _saving,
                onPressed: _saving || _user == null ? null : _save),
          ],
        ),
      ),
    );
  }
}
