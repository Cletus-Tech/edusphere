import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/state_views.dart';

class SupportInboxScreen extends StatefulWidget {
  const SupportInboxScreen({super.key});

  @override
  State<SupportInboxScreen> createState() => _SupportInboxScreenState();
}

class _SupportInboxScreenState extends State<SupportInboxScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  String _filter = 'all';
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String? _updatingId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Stream<List<Map<String, dynamic>>> get _requests => _client
      .from('lenora_support_requests')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false);

  Future<void> _setStatus(String id, String status) async {
    setState(() => _updatingId = id);
    try {
      await _client.from('lenora_support_requests').update({
        'status': status,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Request marked ${_label(status).toLowerCase()}.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update this request. Check administrator access.')),
      );
    } finally {
      if (mounted) setState(() => _updatingId = null);
    }
  }

  String _label(String status) => switch (status) {
        'in_review' => 'In Review',
        'resolved' => 'Resolved',
        _ => 'New',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Support & Feedback Inbox')),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _requests,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
          if (snapshot.hasError) {
            return const ErrorView(
              message: 'Feedback could not be loaded. Confirm administrator access and support-request permissions.',
            );
          }
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final newCount = rows.where((r) => (r['status'] as String? ?? 'open') == 'open').length;
          final filtered = rows.where((row) {
            final status = row['status'] as String? ?? 'open';
            final matchesStatus = _filter == 'all' || status == _filter;
            final matchesQuery = _query.isEmpty ||
                (row['subject']?.toString().toLowerCase().contains(_query) ?? false) ||
                (row['message']?.toString().toLowerCase().contains(_query) ?? false) ||
                (row['user_id']?.toString().toLowerCase().contains(_query) ?? false);
            return matchesStatus && matchesQuery;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${rows.length} submissions · $newCount new',
                        style: AppTextStyles.bodyMedium(
                          Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary,
                        ),
                      ),
                    ),
                    if (newCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('$newCount unread', style: AppTextStyles.bodySmall(AppColors.error)),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search subject, message or user ID',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () { _searchController.clear(); setState(() => _query = ''); },
                      icon: const Icon(Icons.close),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterChip(label: 'All', value: 'all', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                    _FilterChip(label: 'New', value: 'open', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                    _FilterChip(label: 'In review', value: 'in_review', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                    _FilterChip(label: 'Resolved', value: 'resolved', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyView(icon: Icons.inbox_outlined, message: rows.isEmpty ? 'No support requests have been submitted yet.' : 'No requests match these filters or search terms.')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final row = filtered[index];
                          final id = row['id'] as String;
                          final status = row['status'] as String? ?? 'open';
                          final subject = row['subject'] as String? ?? 'No subject';
                          final message = row['message'] as String? ?? '';
                          final created = DateTime.tryParse(row['created_at'] as String? ?? '');
                          final userId = row['user_id'] as String? ?? 'Unknown user';
                          return CustomCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(subject, style: AppTextStyles.titleMedium(
                                      Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary,
                                    ))),
                                    _StatusPill(label: _label(status), status: status),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(message, style: AppTextStyles.bodyMedium(
                                  Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary,
                                )),
                                const SizedBox(height: 12),
                                Text('User: $userId', style: AppTextStyles.bodySmall(AppColors.textSecondary)),
                                if (created != null)
                                  Text('Submitted: ${created.toLocal()}', style: AppTextStyles.bodySmall(AppColors.textSecondary)),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Text('Update status'),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: DropdownButton<String>(
                                        isExpanded: true,
                                        value: status == 'in_review' || status == 'resolved' ? status : 'open',
                                        items: const [
                                          DropdownMenuItem(value: 'open', child: Text('New')),
                                          DropdownMenuItem(value: 'in_review', child: Text('In Review')),
                                          DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                                        ],
                                        onChanged: _updatingId == id || status == 'closed'
                                            ? null
                                            : (value) {
                                                if (value != null && value != status) _setStatus(id, value);
                                              },
                                      ),
                                    ),
                                    if (_updatingId == id)
                                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final ValueChanged<String> onTap;

  const _FilterChip({required this.label, required this.value, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(label), selected: selected == value, onSelected: (_) => onTap(value)),
      );
}

class _StatusPill extends StatelessWidget {
  final String label;
  final String status;

  const _StatusPill({required this.label, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = status == 'resolved'
        ? AppColors.success
        : status == 'in_review'
            ? AppColors.primaryBlue
            : AppColors.highlightOrange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: AppTextStyles.bodySmall(color)),
    );
  }
}
