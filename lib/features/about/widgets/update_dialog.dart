import 'package:flutter/material.dart';

import '../../../constants/app_constants.dart';
import '../../../core/design_system/app_dialog.dart';
import '../../../core/design_system/app_feedback.dart';
import '../../../services/app_update_service.dart';
import '../../../theme/app_theme.dart';

/// 检查更新：检查中通过 [onBusy] 通知调用方显示进度；有新版本时弹出更新对话框。
Future<void> checkAndShowUpdate(
  BuildContext context, {
  AppUpdateService? service,
  ValueChanged<bool>? onBusy,
}) async {
  final updater = service ?? AppUpdateService();
  onBusy?.call(true);
  final ReleaseInfo? release;
  try {
    release = await updater.checkForUpdate();
  } on UpdateException catch (error) {
    onBusy?.call(false);
    if (context.mounted) {
      AppFeedback.showToast(context, error.message, isError: true);
    }
    return;
  } catch (_) {
    onBusy?.call(false);
    if (context.mounted) {
      AppFeedback.showToast(context, '检查更新失败，请稍后重试', isError: true);
    }
    return;
  }
  onBusy?.call(false);
  if (!context.mounted) return;
  if (release == null) {
    AppFeedback.showToast(context, '已是最新版本 ${AppConstants.fullVersion}');
    return;
  }
  final found = release;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(release: found, service: updater),
  );
}

enum _Phase { idle, downloading, needsPermission, failed }

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.release, required this.service});

  final ReleaseInfo release;
  final AppUpdateService service;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  _Phase _phase = _Phase.idle;
  double _progress = 0;
  String? _error;

  bool get _downloading => _phase == _Phase.downloading;

  Future<void> _start() async {
    AppHaptics.selection();
    setState(() {
      _phase = _Phase.downloading;
      _progress = 0;
      _error = null;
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
        if (mounted) setState(() => _phase = _Phase.needsPermission);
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

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.failed;
      _error = message;
    });
  }

  String get _primaryLabel => switch (_phase) {
        _Phase.idle => '下载并安装',
        _Phase.downloading => '下载中 ${(_progress * 100).round()}%',
        _Phase.needsPermission => '已允许，继续安装',
        _Phase.failed => '重试',
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final notes = widget.release.notes;
    final isFailed = _phase == _Phase.failed;

    return PopScope(
      canPop: !_downloading,
      child: AppDialogFrame(
        icon: isFailed
            ? Icons.error_outline_rounded
            : Icons.system_update_rounded,
        destructive: isFailed,
        title: '发现新版本',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${AppConstants.fullVersion}  →  ${widget.release.label}',
              style: TextStyle(
                color: palette.ink,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Flexible(
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 160),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SingleChildScrollView(
                    child: Text(notes, textAlign: TextAlign.start),
                  ),
                ),
              ),
            ],
            if (_downloading) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 6,
                ),
              ),
            ],
            if (_phase == _Phase.needsPermission) ...[
              const SizedBox(height: 12),
              const Text('请在系统设置中允许本应用安装未知应用，返回后点击继续。'),
            ],
            if (isFailed && _error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: palette.danger)),
            ],
          ],
        ),
        actions: (dialogContext) => [
          Expanded(
            child: OutlinedButton(
              onPressed:
                  _downloading ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('稍后'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: _downloading ? null : _start,
              child: Text(_primaryLabel),
            ),
          ),
        ],
      ),
    );
  }
}
