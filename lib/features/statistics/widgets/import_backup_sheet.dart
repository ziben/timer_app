import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';

class ImportBackupSheet extends StatefulWidget {
  const ImportBackupSheet({super.key, required this.recordsProvider});

  final RecordsProvider recordsProvider;

  @override
  State<ImportBackupSheet> createState() => _ImportBackupSheetState();
}

class _ImportBackupSheetState extends State<ImportBackupSheet> {
  final TextEditingController _controller = TextEditingController();
  String? _inlineError;
  bool _isImporting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    AppHaptics.selection();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text;
    if (text != null && text.isNotEmpty) {
      setState(() {
        _controller.text = text;
        _inlineError = null;
      });
    }
  }

  Future<void> _submitImport() async {
    if (_isImporting) return;
    AppHaptics.selection();
    setState(() {
      _isImporting = true;
      _inlineError = null;
    });

    final res = await widget.recordsProvider
        .importRecordsFromJson(_controller.text);
    if (!mounted) return;

    if (res.hasError) {
      setState(() {
        _isImporting = false;
        _inlineError = res.errorMessage;
      });
      return;
    }

    Navigator.of(context).pop(res);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: FrostedChromeBar(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            semanticLabel: '导入备份',
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '导入备份',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _isImporting ? null : _pasteFromClipboard,
                        child: const Text('粘贴'),
                      ),
                      TextButton(
                        onPressed: _isImporting ? null : _submitImport,
                        child: Text(_isImporting ? '导入中...' : '导入'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _controller,
                    minLines: 4,
                    maxLines: 6,
                    onChanged: (_) {
                      if (_inlineError != null) {
                        setState(() => _inlineError = null);
                      }
                    },
                    decoration: const InputDecoration(
                      hintText: '粘贴之前导出的 JSON 备份内容',
                    ),
                  ),
                  if (_inlineError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _inlineError!,
                      style: TextStyle(
                        color: palette.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
