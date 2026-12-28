import 'package:flutter/material.dart';
import '../../services/cbt/gigatic_proctoring_service.dart';

/// Incident explanation page shown after the server has locked a flagged
/// exam session. This page does not reopen or resume the submitted attempt.
class MalpracticeIncidentScreen extends StatefulWidget {
  final String sessionId;
  final String incidentId;

  const MalpracticeIncidentScreen({
    super.key,
    required this.sessionId,
    required this.incidentId,
  });

  @override
  State<MalpracticeIncidentScreen> createState() => _MalpracticeIncidentScreenState();
}

class _MalpracticeIncidentScreenState extends State<MalpracticeIncidentScreen> {
  final _controller = TextEditingController();
  final _service = GigaticProctoringService();
  bool _saving = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final explanation = _controller.text.trim();
    if (explanation.length < 10) {
      setState(() => _error = 'Please explain what happened in at least 10 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _service.submitExplanation(
        sessionId: widget.sessionId,
        incidentId: widget.incidentId,
        explanation: explanation,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _sent = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _sent,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Malpractice incident'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(Icons.gpp_bad_outlined, size: 54, color: Colors.deepOrange),
              const SizedBox(height: 18),
              Text(
                _sent ? 'Explanation received' : 'Your exam has been closed',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                _sent
                    ? 'Your explanation has been attached to the incident for administrator review. The exam remains closed while it is reviewed.'
                    : 'The proctoring system detected that your face was no longer visible. Your exam has been locked and the incident has been sent to the administrators as suspected malpractice.',
                textAlign: TextAlign.center,
              ),
              if (!_sent) ...[
                const SizedBox(height: 26),
                Text(
                  'Explain what happened',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _controller,
                  minLines: 5,
                  maxLines: 9,
                  maxLength: 3000,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'If there was a camera, lighting, network, or other issue, explain it here.',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit explanation'),
                ),
              ] else
                FilledButton(
                  onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                  child: const Text('Return to dashboard'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
