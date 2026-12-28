import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/personal_feature_models.dart';
import '../../repositories/personal_feature_repository.dart';
import '../../shared/widgets/state_views.dart';

class PersonalCertificatesScreen extends StatelessWidget {
  const PersonalCertificatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = PersonalFeatureRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('My Certificates')),
      body: StreamBuilder<List<UserCertificate>>(
        stream: repository.watchCertificates(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ErrorView(message: 'Could not load certificates.');
          }
          if (!snapshot.hasData) return const LoadingView();
          final certificates = snapshot.data!;
          if (certificates.isEmpty) {
            return const EmptyView(
              message: 'No earned certificates are available.',
              icon: Icons.workspace_premium_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: certificates.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final certificate = certificates[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(certificate.title),
                subtitle: Text(
                  [
                    if (certificate.issuer != null && certificate.issuer!.isNotEmpty)
                      certificate.issuer!,
                    'Issued ${certificate.issuedAt.toLocal().toString().split(' ').first}',
                    if (certificate.verificationCode != null &&
                        certificate.verificationCode!.isNotEmpty)
                      'Verification: ${certificate.verificationCode}',
                  ].join('\n'),
                ),
                isThreeLine: true,
                trailing: certificate.downloadUrl == null
                    ? null
                    : IconButton(
                        tooltip: 'Open certificate',
                        onPressed: () async {
                          final uri = Uri.tryParse(certificate.downloadUrl!);
                          if (uri == null ||
                              !await launchUrl(uri,
                                  mode: LaunchMode.externalApplication)) {
                            if (context.mounted) {
                              AppSnackbar.error(context, 'Could not open this certificate.');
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
