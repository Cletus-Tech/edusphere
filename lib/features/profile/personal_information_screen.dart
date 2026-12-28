import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/constants/storage_paths.dart';
import '../../core/utils/file_validator.dart';
import '../../core/utils/result.dart';
import '../../models/user_model.dart';
import '../../repositories/user_repository.dart';
import '../../services/firebase/auth_service.dart';
import '../../services/firebase/storage_service.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/state_views.dart';

class PersonalInformationScreen extends StatefulWidget {
  const PersonalInformationScreen({super.key});

  @override
  State<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _userRepository = UserRepository();
  final _storageService = StorageService();

  UserModel? _profile;
  Uint8List? _avatarBytes;
  String? _avatarFileName;
  String? _loadError;
  bool _loading = true;
  bool _saving = false;

  String? get _uid => AuthService().currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final uid = _uid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _loadError = 'Sign in to edit your personal information.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _loadError = null;
    });
    final result = await _userRepository.getById(uid);
    if (!mounted) return;
    switch (result) {
      case Success(data: final profile):
        if (profile == null) {
          setState(() {
            _loading = false;
            _loadError = 'Your profile could not be found. Please try again.';
          });
          return;
        }
        setState(() {
          _profile = profile;
          _nameController.text = profile.fullName;
          _loading = false;
        });
      case Failure(message: final message):
        setState(() {
          _loadError = message;
          _loading = false;
        });
    }
  }

  Future<void> _pickAvatar() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null) return;

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      if (mounted) {
        AppSnackbar.error(
          context,
          'Could not read the selected image. Please choose it again.',
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _avatarBytes = bytes;
      _avatarFileName = file.name;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final profile = _profile;
    if (profile == null) return;

    setState(() => _saving = true);
    String? avatarUrl;
    final bytes = _avatarBytes;
    final fileName = _avatarFileName;
    if (bytes != null && fileName != null) {
      final extension = FileValidator.extensionOf(fileName);
      if (extension == null) {
        setState(() => _saving = false);
        AppSnackbar.error(context, 'The selected image must have a file extension.');
        return;
      }
      final upload = await _storageService.uploadFile(
        path: StoragePaths.userAvatar(profile.uid, extension: extension),
        bytes: bytes,
        fileName: fileName,
      );
      if (!mounted) return;
      switch (upload) {
        case Success(data: final url):
          avatarUrl = url;
        case Failure(message: final message):
          setState(() => _saving = false);
          AppSnackbar.error(context, message);
          return;
      }
    }

    final result = await _userRepository.updatePersonalInfo(
      uid: profile.uid,
      fullName: _nameController.text.trim(),
      avatarUrl: avatarUrl,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Success():
        Navigator.of(context).pop(true);
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Information')),
      body: _loading
          ? const LoadingView()
          : _loadError != null
              ? ErrorView(message: _loadError!, onRetry: _loadProfile)
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          Center(
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                _avatarBytes != null
                                    ? CircleAvatar(
                                        radius: 48,
                                        backgroundImage:
                                            MemoryImage(_avatarBytes!),
                                      )
                                    : AppAvatar(
                                        photoUrl: _profile?.photoUrl,
                                        name: _profile?.fullName,
                                        radius: 48,
                                      ),
                                IconButton.filled(
                                  tooltip: 'Change profile picture',
                                  onPressed: _saving ? null : _pickAvatar,
                                  icon: const Icon(Icons.photo_camera_outlined),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            maxLength: 80,
                            decoration: const InputDecoration(
                              labelText: 'Display name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter your display name.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            child: Text(_profile?.email ?? ''),
                          ),
                          const SizedBox(height: 28),
                          PrimaryButton(
                            label: 'Save changes',
                            onPressed: _saving ? null : _save,
                            isLoading: _saving,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}
