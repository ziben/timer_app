import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 单层 RepaintBoundary 极简渐变微光画布，避免多层模糊与圆球堆叠开销。
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _AmbientWashPainter(
                canvasColor: palette.canvas,
                primaryTint: palette.orbPrimary,
                secondaryTint: palette.orbSecondary,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _AmbientWashPainter extends CustomPainter {
  const _AmbientWashPainter({
    required this.canvasColor,
    required this.primaryTint,
    required this.secondaryTint,
  });

  final Color canvasColor;
  final Color primaryTint;
  final Color secondaryTint;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = canvasColor);

    final topLeftPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, -0.92),
        radius: 0.9,
        colors: [primaryTint, primaryTint.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.drawRect(rect, topLeftPaint);

    final midRightPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.95, 0.05),
        radius: 0.85,
        colors: [secondaryTint, secondaryTint.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.drawRect(rect, midRightPaint);
  }

  @override
  bool shouldRepaint(covariant _AmbientWashPainter oldDelegate) {
    return oldDelegate.canvasColor != canvasColor ||
        oldDelegate.primaryTint != primaryTint ||
        oldDelegate.secondaryTint != secondaryTint;
  }
}

/// 轻量表面容器：保留已有外部 API，默认低成本纯色边框渲染，按需启用磨砂。
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.tint,
    this.blurSigma = 16,
    this.useBlur = true,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color? tint;
  final double blurSigma;
  final bool useBlur;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final effectiveTint = tint ?? palette.glassTint;
    final reduceTransparency =
        MediaQuery.maybeOf(context)?.highContrast ?? false;
    final skipBlur = !useBlur || reduceTransparency;
    final fill = effectiveTint.withValues(
      alpha: reduceTransparency ? 0.98 : (skipBlur ? 0.92 : 0.80),
    );

    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        border: Border.all(
          color: palette.line,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.glassShadow,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );

    return Semantics(
      container: true,
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: skipBlur
            ? content
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: content,
              ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.tint,
    this.foregroundColor,
    this.useBlur = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? tint;
  final Color? foregroundColor;
  final bool useBlur;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final effectiveFg = foregroundColor ?? palette.ink;

    return LiquidGlassSurface(
      borderRadius: BorderRadius.circular(16),
      tint: tint ?? palette.surface,
      useBlur: useBlur,
      semanticLabel: tooltip,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
        color: effectiveFg,
        splashRadius: 21,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      ),
    );
  }
}

class GlassActionButton extends StatelessWidget {
  const GlassActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.tint,
    this.foregroundColor,
    this.isPrimary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? tint;
  final Color? foregroundColor;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onPressed != null;
    final effectiveTint =
        enabled ? (tint ?? palette.surface) : palette.surfaceMuted;
    final effectiveForeground =
        enabled ? (foregroundColor ?? palette.ink) : palette.muted;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return AnimatedOpacity(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
      opacity: enabled ? 1 : 0.7,
      child: LiquidGlassSurface(
        borderRadius: BorderRadius.circular(24),
        tint: effectiveTint,
        useBlur: false,
        semanticLabel: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(24),
            focusColor: palette.accentSoft.withValues(alpha: 0.8),
            overlayColor: WidgetStateProperty.resolveWith(
              (states) {
                if (states.contains(WidgetState.pressed)) {
                  return effectiveForeground.withValues(alpha: 0.12);
                }
                if (states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)) {
                  return effectiveForeground.withValues(alpha: 0.08);
                }
                return Colors.transparent;
              },
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: effectiveForeground, size: 19),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: effectiveForeground,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
