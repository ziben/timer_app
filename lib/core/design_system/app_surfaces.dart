import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'app_tokens.dart';

/// 零 BackdropFilter 开销的精密表面容器，支持细腻边框与可选点击交互。
class InstrumentCard extends StatelessWidget {
  const InstrumentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.margin,
    this.borderRadius = AppRadius.xl,
    this.color,
    this.borderColor,
    this.onTap,
    this.elevated = false,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool elevated;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(borderRadius);
    final bg = color ?? palette.surface;
    final stroke = borderColor ?? palette.line;

    final decoration = BoxDecoration(
      color: bg,
      borderRadius: radius,
      border: Border.all(color: stroke),
      boxShadow: elevated
          ? [
              BoxShadow(
                color: palette.ink.withValues(alpha: 0.06),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ]
          : null,
    );

    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: content,
        ),
      );
    }

    return Semantics(
      container: semanticLabel != null,
      label: semanticLabel,
      child: Container(
        margin: margin,
        decoration: decoration,
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}

/// 轻触按压缩放按钮（无离屏 BackdropFilter 开销，尊重系统减弱动效设置）。
class TactileButton extends StatefulWidget {
  const TactileButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.isPrimary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool isPrimary;

  @override
  State<TactileButton> createState() => _TactileButtonState();
}

class _TactileButtonState extends State<TactileButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = widget.onPressed != null;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final bg = enabled
        ? (widget.backgroundColor ??
            (widget.isPrimary ? palette.accent : palette.surface))
        : palette.surfaceMuted;
    final fg = enabled
        ? (widget.foregroundColor ??
            (widget.isPrimary ? Colors.white : palette.ink))
        : palette.muted;
    final stroke = widget.borderColor ??
        (widget.isPrimary ? Colors.transparent : palette.line);

    return AnimatedScale(
      scale: (_pressed && enabled && !reduceMotion) ? 0.97 : 1.0,
      duration: reduceMotion ? Duration.zero : AppMotion.fast,
      curve: AppMotion.easeOut,
      child: AnimatedOpacity(
        duration: reduceMotion ? Duration.zero : AppMotion.fast,
        opacity: enabled ? 1.0 : 0.68,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.xxl),
            border: Border.all(color: stroke),
            boxShadow: (enabled && widget.isPrimary)
                ? [
                    BoxShadow(
                      color: bg.withValues(alpha: 0.22),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.xxl),
            child: InkWell(
              onTap: widget.onPressed,
              onHighlightChanged: (v) {
                if (_pressed != v) setState(() => _pressed = v);
              },
              borderRadius: BorderRadius.circular(AppRadius.xxl),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.icon, color: fg, size: 19),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        widget.label,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 轻触图标按钮，无 BackdropFilter，保证滚动与高频刷新流畅。
class TactileIconButton extends StatelessWidget {
  const TactileIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.backgroundColor,
    this.foregroundColor,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = foregroundColor ?? palette.ink;
    final bg = backgroundColor ?? palette.surface.withValues(alpha: 0.85);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
        color: fg,
        splashRadius: 20,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

/// 专用于底部悬浮导航条与 Modal Sheet 的轻量磨砂容器（受 RepaintBoundary 隔离）。
class FrostedChromeBar extends StatelessWidget {
  const FrostedChromeBar({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.blurSigma = 14,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final double blurSigma;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduceTransparency =
        MediaQuery.maybeOf(context)?.highContrast ?? false;
    final bg = palette.glassTint.withValues(
      alpha: reduceTransparency ? 0.98 : 0.84,
    );

    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
        border: Border.all(color: palette.line),
        boxShadow: [
          BoxShadow(
            color: palette.ink.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );

    return RepaintBoundary(
      child: Semantics(
        container: semanticLabel != null,
        label: semanticLabel,
        child: ClipRRect(
          borderRadius: borderRadius,
          child: reduceTransparency
              ? decorated
              : BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  ),
                  child: decorated,
                ),
        ),
      ),
    );
  }
}
