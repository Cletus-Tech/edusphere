class AcademicNewsModel {
  final String id, title, summary, body, newsType, audience;
  final String? sourceName, sourceUrl, imageUrl, institutionId;
  final List<String> tags;
  final bool isPinned;
  final DateTime? publishedAt;
  const AcademicNewsModel({required this.id, required this.title, required this.summary, required this.body, required this.newsType, required this.audience, this.sourceName, this.sourceUrl, this.imageUrl, this.institutionId, this.tags = const [], this.isPinned = false, this.publishedAt});
  factory AcademicNewsModel.fromMap(Map<String, dynamic> map) => AcademicNewsModel(
    id: map['id']?.toString() ?? '', title: map['title']?.toString() ?? '',
    summary: map['summary']?.toString() ?? '', body: map['body']?.toString() ?? '',
    newsType: map['news_type']?.toString() ?? 'general', audience: map['audience']?.toString() ?? 'all',
    sourceName: map['source_name']?.toString(), sourceUrl: map['source_url']?.toString(),
    imageUrl: map['image_url']?.toString(), institutionId: map['institution_id']?.toString(),
    tags: (map['tags'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
    isPinned: map['is_pinned'] as bool? ?? false,
    publishedAt: DateTime.tryParse(map['published_at']?.toString() ?? '')?.toLocal(),
  );
  String get categoryLabel => switch (newsType) {
    'admission' => 'Admissions', 'exam_update' => 'Exam update',
    'institution_news' => 'Institution news', 'scholarship' => 'Scholarship',
    'deadline' => 'Deadline', _ => 'Education news',
  };
  String get relativeDate {
    final date = publishedAt;
    if (date == null) return 'Recently published';
    final d = DateTime.now().difference(date);
    if (d.inMinutes < 60) return d.inMinutes.clamp(1, 59).toString() + ' min ago';
    if (d.inHours < 24) return d.inHours.toString() + ' hr ago';
    if (d.inDays < 7) return d.inDays.toString() + ' days ago';
    return date.toIso8601String().substring(0, 10);
  }
}
