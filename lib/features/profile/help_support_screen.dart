import 'package:flutter/material.dart';

import '../../core/utils/result.dart';
import '../../repositories/personal_feature_repository.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/state_views.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final _repository = PersonalFeatureRepository();
  bool _saving = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final result = await _repository.submitSupportRequest(
      subject: _subjectController.text,
      message: _messageController.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Success():
        _subjectController.clear();
        _messageController.clear();
        AppSnackbar.success(context, 'Support request submitted.');
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Send a support request to the Lenora team.',
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _subjectController,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    prefixIcon: Icon(Icons.title),
                  ),
                  maxLength: 120,
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter a subject.'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _messageController,
                  decoration: const InputDecoration(
                    labelText: 'Message',
                    alignLabelWithHint: true,
                  ),
                  minLines: 6,
                  maxLines: 12,
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter a message.'
                          : null,
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: 'Submit request',
                  isLoading: _saving,
                  onPressed: _saving ? null : _submit,
                  icon: Icons.send_outlined,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
