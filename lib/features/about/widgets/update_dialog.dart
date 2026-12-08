import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../services/app_update_service.dart';
import '../../../theme/app_theme.dart';

Future<void> checkAndShowUpdate(
  BuildContext context, {
  AppUpdateService? service,
}) async {
  final updater = service ?? AppUpdateService();
  AppFeedback.showToast(context, '正在检查更新…');
  final ReleaseInfo? release;
  try {
    release = await updater.checkForUpdate();
  } on UpdateException catch (error) {
    if (context.mounted) {
      AppFeedback.showToast(context, error.message, isError: true);
    }
    return;
  }
  if (!context.mounted) return;
  if (release == null) {
    AppFeedback.showToast(context, '已是最新版本');
    return;
  }
  final found = release;
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(release: found, service: updater),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.release, required this.service});

  final ReleaseInfo release;
  final AppUpdateService service;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  String? _error;
  bool _needsPermission = false;

  bool get _downloading => _progress != null;

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _progress = null;
      _error = message;
    });
  }

  Future<void> _start() async {
    setState(() {
      _progress = 0;
      _error = null;
      _needsPermission = false;
    });
    try {
      final path = await widget.service.download(
        widget.release,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!await widget.service.canInstallPackages()) {
        await widget.service.openInstallSettings();
        if (!mounted) return;
        setState(() {
          _progress = null;
          _needsPermission = true;
        });
        return;
      }
      await widget.service.installApk(path);
      if (mounted) Navigator.of(context).pop();
    } on UpdateException catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail('更新失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final notes = widget.release.notes;
    return AlertDialog(
      title: Text('发现新版本 ${widget.release.label}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (notes.isNotEmpty) Text(notes),
            if (_downloading) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _progress),
            ],
            if (_needsPermission) ...[
              const SizedBox(height: 12),
              const Text('请在设置中允许本应用安装未知应用，返回后点“重新安装”。'),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: palette.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _downloading ? null : () => Navigator.of(context).pop(),
          child: const Text('稍后'),
        ),
        FilledButton(
          onPressed: _downloading ? null : _start,
          child: Text(
            _error != null || _needsPermission ? '重新安装' : '下载并安装',
          ),
        ),
      ],
    );
  }
}
