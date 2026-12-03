import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.tint = Colors.white,
    this.blurSigma = 22,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color tint;
  final double blurSigma;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.maybeOf(context);
    final reduceTransparency = mediaQuery?.highContrast ?? false;
    final fill = tint.withValues(alpha: reduceTransparency ? 0.98 : 0.72);
    final highlight = Colors.white.withValues(
      alpha: reduceTransparency ? 0.75 : 0.42,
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
                    Colors.black.withValues(
                      alpha: reduceTransparency ? 0.06 : 0.1,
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
        child: reduceTransparency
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
    this.tint = Colors.white,
    this.foregroundColor = AppColors.ink,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color tint;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: BorderRadius.circular(18),
      tint: tint,
      semanticLabel: tooltip,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon),
        color: foregroundColor,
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
    this.tint = Colors.white,
    this.foregroundColor = AppColors.ink,
    this.isPrimary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color tint;
  final Color foregroundColor;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final effectiveTint = enabled ? tint : AppColors.surfaceMuted;
    final effectiveForeground = enabled ? foregroundColor : AppColors.muted;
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
            focusColor: AppColors.accentSoft.withValues(alpha: 0.8),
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
