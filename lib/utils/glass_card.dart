import 'dart:ui';
import 'package:flutter/material.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const GlassCard({
    super.key,
    required this.child,
    this.blur = 10.0,
    this.opacity = 0.2,
    this.padding,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Light mode uses a solid-ish white card to keep a clean look,
    // Dark mode gets the full translucent frosted glass effect.
    Color baseColor = isDark ? Colors.white : Colors.white;
    double resolvedOpacity = isDark ? opacity : 0.8;
    double resolvedBlur = isDark ? blur : 0.0;

    Widget card = Container(
      padding: padding ?? const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: resolvedOpacity),
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.black.withValues(alpha: 0.05),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 15,
            spreadRadius: -5,
          ),
        ],
      ),
      child: child,
    );

    if (resolvedBlur > 0) {
      card = ClipRRect(
        borderRadius: BorderRadius.circular(24.0),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: resolvedBlur, sigmaY: resolvedBlur),
          child: card,
        ),
      );
    }

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24.0),
          child: card,
        ),
      );
    }

    return card;
  }
}
