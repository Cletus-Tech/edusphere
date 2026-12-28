import 'package:flutter/material.dart';

import '../../core/utils/result.dart';
import '../../models/personal_feature_models.dart';
import '../../repositories/personal_feature_repository.dart';
import '../../shared/dialogs/app_dialog.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';

class PersonalNotesScreen extends StatefulWidget {
  const PersonalNotesScreen({super.key});

  @override
  State<PersonalNotesScreen> createState() => _PersonalNotesScreenState();
}

class _PersonalNotesScreenState extends State<PersonalNotesScreen> {
  final _repository = PersonalFeatureRepository();
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createOrEdit({PersonalNote? note}) async {
    final titleController = TextEditingController(text: note?.title ?? '');
    final bodyController = TextEditingController(text: note?.body ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(note == null ? 'New note' : 'Edit note'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bodyController,
                maxLines: 8,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final title = titleController.text.trim();
    final body = bodyController.text.trim();
    if (title.isEmpty || body.isEmpty) {
      if (mounted) AppSnackbar.error(context, 'Add both a title and note text.');
      return;
    }
    final result = note == null
        ? await _repository.createNote(title: title, body: body)
        : await _repository.updateNote(note.copyWith(title: title, body: body));
    if (!mounted) return;
    switch (result) {
      case Success():
        AppSnackbar.success(context, note == null ? 'Note created.' : 'Note updated.');
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  Future<void> _delete(PersonalNote note) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Delete note?',
      message: 'This note will be permanently removed.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true) return;
    final result = await _repository.deleteNote(note.id);
    if (!mounted) return;
    switch (result) {
      case Success():
        AppSnackbar.success(context, 'Note deleted.');
      case Failure(message: final message):
        AppSnackbar.error(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Notes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createOrEdit(),
        icon: const Icon(Icons.add),
        label: const Text('New note'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search notes',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<PersonalNote>>(
              stream: _repository.watchNotes(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load notes.',
                    onRetry: () => setState(() {}),
                  );
                }
                if (!snapshot.hasData) return const LoadingView();
                final notes = snapshot.data!.where((note) {
                  if (_query.isEmpty) return true;
                  return note.title.toLowerCase().contains(_query) ||
                      note.body.toLowerCase().contains(_query);
                }).toList();
                if (notes.isEmpty) {
                  return const EmptyView(
                    message: 'No saved notes.',
                    icon: Icons.note_outlined,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: notes.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final note = notes[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(note.title),
                      subtitle: Text(
                        note.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit',
                            onPressed: () => _createOrEdit(note: note),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () => _delete(note),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
