import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../../../services/novel/jamb_novel_ocr_service.dart';
import '../../../core/enums/learning_material_type.dart';
import '../../../core/enums/material_publication_status.dart';
import '../../../core/utils/result.dart';
import '../../../models/learning_material_model.dart';
import '../../../models/upload_task_model.dart';
import '../../../repositories/learning_material_repository.dart';
import '../../../services/firebase/auth_service.dart';
import '../../../services/upload/upload_engine.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';

class JambNovelImportScreen extends StatefulWidget {
  const JambNovelImportScreen({super.key});
  @override
  State<JambNovelImportScreen> createState() => _JambNovelImportScreenState();
}
class _JambNovelImportScreenState extends State<JambNovelImportScreen> {
  final _repository = LearningMaterialRepository();
  final List<PlatformFile> _files = [];
  bool _processing = false;
  int _completed = 0;
  String _status = '';

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: const ['pdf', 'txt'],
      allowMultiple: true, withData: true,
    );
    if (result == null || !mounted) return;
    setState(() { _files..clear()..addAll(result.files.where((f) => f.bytes != null)); });
  }

  String _titleFromFile(String name) =>
      name.replaceFirst(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' ').trim();

  Future<({String text, int? pages})> _extract(PlatformFile file) async {
    final bytes = file.bytes!;
    if (file.extension?.toLowerCase() == 'txt') {
      return (text: utf8.decode(bytes, allowMalformed: true), pages: null);
    }
    final document = PdfDocument(inputBytes: bytes);
    try {
      final pageCount = document.pages.count;
      final embeddedText = PdfTextExtractor(document).extractText();
      // Searchable PDFs take the fast path. Image-only/scanned PDFs fall
      // through to on-device OCR; the source PDF never leaves this device
      // until the normal material-file upload step.
      if (embeddedText.trim().length >= 40) {
        return (text: embeddedText, pages: pageCount);
      }
      if (!JambNovelOcrService.isSupported) {
        throw Exception('This scanned PDF needs the Lenora Android/iOS app for offline OCR. Open the importer in the mobile app.');
      }
      final recognised = await JambNovelOcrService.extractPdf(
        bytes,
        onPage: (page, total) {
          if (mounted) setState(() => _status = 'Recognising scanned page $page of $total…');
        },
      );
      final combined = [embeddedText, recognised].where((value) => value.trim().isNotEmpty).join('\n');
      if (combined.trim().length < 40) {
        throw Exception('OCR could not recognise enough readable text. Check the PDF page quality or scan resolution.');
      }
      return (text: combined, pages: pageCount);
    } finally { document.dispose(); }
  }

  List<Map<String, String>> _chapters(String source) {
    final text = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').replaceAll('\u0000', '').trim();
    if (text.isEmpty) return [];
    final heading = RegExp(
      r'^\s*(chapter\s+(?:[0-9]+|[ivxlcdm]+|[a-z][a-z -]*)(?:\s*[:.\-].*)?|prologue|epilogue|preface|introduction|appendix\b.*)\s*$',
      caseSensitive: false,
    );
    final sections = <Map<String, String>>[];
    var title = 'Full Novel';
    final buffer = StringBuffer();
    var foundHeading = false;
    for (final line in text.split('\n')) {
      if (heading.hasMatch(line) && line.trim().length < 100) {
        if (buffer.toString().trim().isNotEmpty) sections.add({'title': title, 'content': buffer.toString().trim()});
        title = line.trim().replaceAll(RegExp(r'\s+'), ' ');
        buffer.clear();
        foundHeading = true;
      } else { buffer.writeln(line); }
    }
    if (buffer.toString().trim().isNotEmpty) {
      sections.add({'title': foundHeading ? title : 'Full Novel', 'content': buffer.toString().trim()});
    }
    return sections;
  }

  Future<void> _waitForUpload(UploadTaskModel task) async {
    final current = UploadEngine.instance.tasks.where((item) => item.taskId == task.taskId);
    if (current.isNotEmpty && current.first.status.name == 'success') return;
    if (current.isNotEmpty && ['failed', 'cancelled'].contains(current.first.status.name)) {
      throw Exception(current.first.errorMessage ?? 'Upload failed.');
    }
    final done = Completer<void>();
    void inspect(Iterable<UploadTaskModel> tasks) {
      for (final item in tasks.where((item) => item.taskId == task.taskId)) {
        if (item.status.name == 'success' && !done.isCompleted) done.complete();
        if (['failed', 'cancelled'].contains(item.status.name) && !done.isCompleted) {
          done.completeError(Exception(item.errorMessage ?? 'Upload failed.'));
        }
      }
    }
    // Subscribe first, then inspect the live snapshot to close the same
    // fast-upload race handled by the regular Material Editor.
    late StreamSubscription<List<UploadTaskModel>> sub;
    sub = UploadEngine.instance.watchTasks().listen(inspect);
    inspect(UploadEngine.instance.tasks);
    try { await done.future.timeout(const Duration(minutes: 10)); }
    finally { await sub.cancel(); }
  }

  Future<void> _importAll() async {
    if (_files.isEmpty || _processing) return;
    final uid = AuthService().currentUser?.uid ?? '';
    if (uid.isEmpty) { AppSnackbar.error(context, 'Your admin session has expired. Sign in again.'); return; }
    setState(() { _processing = true; _completed = 0; _status = 'Preparing novel files…'; });
    var imported = 0;
    final errors = <String>[];
    for (final file in List<PlatformFile>.from(_files)) {
      if (!mounted) return;
      try {
        setState(() => _status = 'Extracting ${file.name}…');
        final extracted = await _extract(file);
        final chapters = _chapters(extracted.text);
        if (chapters.isEmpty) throw Exception('No readable text was extracted. The PDF may be image-based or have poor scan quality.');
        final now = DateTime.now();
        final material = LearningMaterialModel(
          materialId: _repository.newId(), title: _titleFromFile(file.name),
          description: 'JAMB Literature-in-English prescribed novel.',
          type: LearningMaterialType.pdf, authorId: uid, createdAt: now, updatedAt: now,
          tags: const ['jamb-novel', 'novel', 'literature-in-english'],
          topic: 'JAMB Novel', examTrack: 'JAMB', audienceSegment: 'prevarsity',
          status: MaterialPublicationStatus.draft, downloadsEnabled: true,
          pageCount: extracted.pages,
          richTextContent: jsonEncode({'format': 'lenora_jamb_novel_v1', 'sourceFile': file.name, 'chapters': chapters}),
        );
        final saved = await _repository.createMaterial(material);
        if (saved case Failure(message: final message)) throw Exception(message);
        setState(() => _status = 'Uploading original file ${file.name}…');
        final queued = await _repository.queueFileUpload(
          material: material, bytes: file.bytes!, fileName: file.name, uid: uid,
        );
        if (queued case Failure(message: final message)) throw Exception(message);
        final task = (queued as Success<UploadTaskModel>).data;
        await _waitForUpload(task);
        final latest = UploadEngine.instance.tasks.firstWhere((item) => item.taskId == task.taskId);
        final attached = await _repository.attachFile(material, latest);
        if (attached case Failure(message: final message)) throw Exception(message);
        imported++;
      } catch (error) { errors.add('${file.name}: $error'); }
      if (mounted) setState(() => _completed++);
    }
    if (!mounted) return;
    setState(() { _processing = false; _status = ''; });
    if (errors.isEmpty) {
      AppSnackbar.success(context, '$imported novel file(s) imported as drafts. Review and publish them from Learning Materials.');
      Navigator.pop(context, true);
    } else {
      AppSnackbar.error(context, '$imported imported; ${errors.length} failed. ${errors.first}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('JAMB Novel Importer')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.accentGreen.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.auto_stories_rounded, color: AppColors.accentGreen, size: 30),
          SizedBox(height: 10),
          Text('Bulk novel upload', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 6),
          Text('Upload PDF or TXT novels. Lenora extracts the text, detects chapter headings, keeps the original file, and prepares a structured draft for review.'),
        ]),
      ),
      const SizedBox(height: 18),
      OutlinedButton.icon(onPressed: _processing ? null : _pickFiles, icon: const Icon(Icons.upload_file_rounded),
        label: Text(_files.isEmpty ? 'Choose novel files' : 'Change selected files')),
      if (_files.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('${_files.length} file(s) selected', style: const TextStyle(fontWeight: FontWeight.w600)),
        ..._files.map((file) => ListTile(contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.description_outlined),
          title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${(file.size / 1024 / 1024).toStringAsFixed(2)} MB'))),
      ],
      if (_processing) ...[
        const SizedBox(height: 18),
        LinearProgressIndicator(value: _files.isEmpty ? null : _completed / _files.length),
        const SizedBox(height: 8), Text(_status), Text('$_completed of ${_files.length} processed'),
      ],
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _files.isEmpty || _processing ? null : _importAll,
        icon: _processing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(Icons.library_add_check_rounded),
        label: Text(_processing ? 'Processing novels…' : 'Extract and import novels'),
      ),
      const SizedBox(height: 10),
      const Text('Imported novels remain unpublished drafts. Review each draft in Learning Materials before publishing.'),
    ]),
  );
}
