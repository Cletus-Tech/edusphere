import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/learning_material_model.dart';
import '../../theme/app_colors.dart';

class JambNovelReaderScreen extends StatefulWidget {
  final LearningMaterialModel material;
  const JambNovelReaderScreen({super.key, required this.material});
  @override
  State<JambNovelReaderScreen> createState() => _JambNovelReaderScreenState();
}
class _JambNovelReaderScreenState extends State<JambNovelReaderScreen> {
  late final List<Map<String, String>> _chapters;
  int _index = 0;
  @override
  void initState() {
    super.initState();
    try {
      final decoded = jsonDecode(widget.material.richTextContent ?? '{}');
      final raw = decoded is Map ? decoded['chapters'] : null;
      _chapters = raw is List ? raw.whereType<Map>().map((item) => {
        'title': item['title']?.toString() ?? 'Chapter',
        'content': item['content']?.toString() ?? '',
      }).toList() : [];
    } catch (_) { _chapters = []; }
  }

  Future<void> _showContents() async {
    final selected = await showModalBottomSheet<int>(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .72,
        child: Column(children: [
          const ListTile(title: Text('Table of contents', style: TextStyle(fontWeight: FontWeight.w700))),
          Expanded(child: ListView.builder(
            itemCount: _chapters.length,
            itemBuilder: (_, i) => ListTile(
              leading: CircleAvatar(radius: 15, child: Text('\${i + 1}', style: const TextStyle(fontSize: 12))),
              title: Text(_chapters[i]['title'] ?? 'Chapter'),
              selected: i == _index,
              onTap: () => Navigator.pop(sheetContext, i),
            ),
          )),
        ]),
      )),
    );
    if (selected != null && mounted) setState(() => _index = selected);
  }

  @override
  Widget build(BuildContext context) {
    if (_chapters.isEmpty) {
      return Scaffold(appBar: AppBar(title: Text(widget.material.title)),
        body: const Center(child: Text('The extracted reading text is not available for this novel.')));
    }
    final chapter = _chapters[_index];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.material.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: 'Table of contents', onPressed: _showContents, icon: const Icon(Icons.toc_rounded))],
      ),
      body: Column(children: [
        LinearProgressIndicator(value: (_index + 1) / _chapters.length, minHeight: 3, color: AppColors.accentGreen),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(22, 24, 22, 30), children: [
          Text('CHAPTER \${_index + 1} OF \${_chapters.length}',
            style: TextStyle(color: AppColors.accentGreen, fontWeight: FontWeight.w700, letterSpacing: 1.1, fontSize: 11)),
          const SizedBox(height: 10),
          Text(chapter['title'] ?? 'Chapter', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 22),
          SelectableText(chapter['content'] ?? '',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.8, fontSize: 16)),
        ])),
        SafeArea(top: false, child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: _index == 0 ? null : () => setState(() => _index--),
              icon: const Icon(Icons.chevron_left_rounded), label: const Text('Previous'),
            )),
            const SizedBox(width: 12),
            Expanded(child: FilledButton.icon(
              onPressed: _index == _chapters.length - 1 ? null : () => setState(() => _index++),
              icon: const Icon(Icons.chevron_right_rounded), label: const Text('Next chapter'),
            )),
          ]),
        )),
      ]),
    );
  }
}
