import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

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
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: palette.canvas),
                Positioned(
                  top: -120,
                  left: -90,
                  child: IgnorePointer(
                    child: Container(
                      width: 340,
                      height: 340,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            palette.orbPrimary,
                            palette.orbPrimary.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 220,
                  right: -110,
                  child: IgnorePointer(
                    child: Container(
                      width: 320,
                      height: 320,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            palette.orbSecondary,
                            palette.orbSecondary.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.tint,
    this.blurSigma = 22,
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
    final mediaQuery = MediaQuery.maybeOf(context);
    final reduceTransparency = mediaQuery?.highContrast ?? false;
    final skipBlur = !useBlur || reduceTransparency;
    final fill =
        effectiveTint.withValues(alpha: reduceTransparency ? 0.98 : 0.72);
    final highlight = palette.glassHighlight.withValues(
      alpha: reduceTransparency ? 0.75 : palette.glassHighlight.a,
    );

    final layered = Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: fill)),
        Padding(padding: padding, child: child),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                border: Border.all(
                  color: highlight,
                  width: reduceTransparency ? 1 : 1.2,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    highlight,
                    Colors.transparent,
                    palette.glassShadow.withValues(
                      alpha: reduceTransparency ? 0.06 : palette.glassShadow.a,
                    ),
                  ],
                  stops: const [0, 0.38, 1],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Semantics(
      container: true,
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: skipBlur
            ? layered
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: layered,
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
      borderRadius: BorderRadius.circular(18),
      tint: tint ?? palette.glassTint,
      useBlur: useBlur,
      semanticLabel: tooltip,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon),
        color: effectiveFg,
        splashRadius: 22,
        constraints: const BoxConstraints.tightFor(width: 46, height: 46),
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
        enabled ? (tint ?? palette.glassTint) : palette.surfaceMuted;
    final effectiveForeground =
        enabled ? (foregroundColor ?? palette.ink) : palette.muted;
    final mediaQuery = MediaQuery.maybeOf(context);
    final reduceMotion = mediaQuery?.disableAnimations ?? false;

    return AnimatedOpacity(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      opacity: enabled ? 1 : 0.72,
      child: LiquidGlassSurface(
        borderRadius: BorderRadius.circular(24),
        tint: effectiveTint,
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
                horizontal: 22,
                vertical: 15,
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
