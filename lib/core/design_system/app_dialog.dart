import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'app_feedback.dart';

class AppDialog {
  const AppDialog._();

  /// 统一的确认对话框。`destructive` 为 true 时使用危险色，并默认聚焦“取消”。
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = '取消',
    IconData icon = Icons.help_outline_rounded,
    bool destructive = false,
  }) async {
    AppHaptics.light();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AppDialogFrame(
        icon: icon,
        destructive: destructive,
        title: title,
        content: Text(message),
        actions: (dialogContext) => [
          Expanded(
            child: OutlinedButton(
              autofocus: destructive,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(cancelLabel),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: dialogContext.palette.danger,
                      foregroundColor: Colors.white,
                    )
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }
}

/// 带图标徽标的对话框外壳：图标、标题居中，内容与按钮行统一间距。
class AppDialogFrame extends StatelessWidget {
  const AppDialogFrame({
    super.key,
    required this.icon,
    required this.title,
    required this.content,
    required this.actions,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final Widget content;
  final List<Widget> Function(BuildContext context) actions;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final badgeBg = destructive ? palette.dangerSoft : palette.accentSoft;
    final badgeFg = destructive ? palette.danger : palette.accentStrong;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: badgeFg, size: 26),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                  ),
                  child: content,
                ),
              ),
              const SizedBox(height: 20),
              Row(children: actions(context)),
            ],
          ),
        ),
      ),
    );
  }
}
