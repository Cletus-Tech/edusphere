import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/personal_feature_models.dart';
import '../../repositories/personal_feature_repository.dart';
import '../../shared/widgets/state_views.dart';

class PersonalDownloadsScreen extends StatelessWidget {
  const PersonalDownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = PersonalFeatureRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('My Downloads')),
      body: StreamBuilder<List<SavedDownload>>(
        stream: repository.watchDownloads(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ErrorView(message: 'Could not load downloads.');
          }
          if (!snapshot.hasData) return const LoadingView();
          final downloads = snapshot.data!;
          if (downloads.isEmpty) {
            return const EmptyView(
              message: 'No downloaded resources yet.',
              icon: Icons.download_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: downloads.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = downloads[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(item.title),
                subtitle: Text(item.fileType.isEmpty ? 'Learning resource' : item.fileType),
                trailing: item.downloadUrl == null
                    ? null
                    : IconButton(
                        tooltip: 'Open',
                        onPressed: () async {
                          final uri = Uri.tryParse(item.downloadUrl!);
                          if (uri == null ||
                              !await launchUrl(uri,
                                  mode: LaunchMode.externalApplication)) {
                            if (context.mounted) {
                              AppSnackbar.error(context, 'Could not open this resource.');
                            }
                          }
                        },
                        icon: const Icon(Icons.open_in_new),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
