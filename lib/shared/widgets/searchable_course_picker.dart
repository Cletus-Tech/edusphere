import 'package:flutter/material.dart';

import '../../core/utils/result.dart';
import '../../models/course_model.dart';
import '../../theme/app_colors.dart';

/// Searchable picker for the academic course/subject catalog.
/// Admins can select an existing record or create a new one from the
/// search text without leaving the form.
Future<CourseModel?> showSearchableCoursePicker({
  required BuildContext context,
  required String title,
  required List<CourseModel> records,
  required Future<Result<CourseModel>> Function(String title) createRecord,
  String createLabel = 'Create new record',
  String? selectedId,
}) async {
  final searchController = TextEditingController();
  CourseModel? selected;
  String? createError;
  var creating = false;

  selected = await showDialog<CourseModel>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final query = searchController.text.trim().toLowerCase();
        final filtered = records.where((record) {
          if (query.isEmpty) return true;
          return record.title.toLowerCase().contains(query) ||
              record.code.toLowerCase().contains(query);
        }).toList()
          ..sort((a, b) {
            if (a.courseId == selectedId) return -1;
            if (b.courseId == selectedId) return 1;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
        final exactMatch = records.any((record) =>
            record.title.trim().toLowerCase() == query && query.isNotEmpty);

        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            height: 430,
            child: Column(
              children: [
                TextField(
                  controller: searchController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Search or type a new title',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (_) => setDialogState(() => createError = null),
                ),
                if (createError != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(createError!, style: const TextStyle(color: AppColors.error)),
                  ),
                ],
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('No matching records. Type a title below to add it.'))
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final record = filtered[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.menu_book_outlined),
                              title: Text(record.title),
                              subtitle: Text(record.code.isEmpty ? 'No course code' : record.code),
                              trailing: record.courseId == selectedId
                                  ? const Icon(Icons.check_circle, color: AppColors.primaryBlue)
                                  : null,
                              onTap: () => Navigator.pop(dialogContext, record),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            if (query.isNotEmpty && !exactMatch)
              TextButton.icon(
                onPressed: creating
                    ? null
                    : () async {
                        setDialogState(() {
                          creating = true;
                          createError = null;
                        });
                        final result = await createRecord(searchController.text.trim());
                        if (!dialogContext.mounted) return;
                        switch (result) {
                          case Success(data: final record):
                            Navigator.pop(dialogContext, record);
                          case Failure(message: final message):
                            setDialogState(() {
                              creating = false;
                              createError = message;
                            });
                        }
                      },
                icon: creating
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_rounded),
                label: Text(creating ? 'Adding…' : createLabel),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    ),
  );

  searchController.dispose();
  return selected;
}
