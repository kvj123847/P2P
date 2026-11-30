import 'package:flutter/material.dart';

/// Opens Home as a floating surface that settles into the full viewport.
Route<void> dashboardEntrance(BuildContext context, Widget dashboard) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    transitionDuration:
        reduced ? Duration.zero : const Duration(milliseconds: 720),
    pageBuilder: (_, animation, secondaryAnimation) => dashboard,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return child;
      }
      return AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, dashboard) {
          final t = animation.value;
          final remaining = 1 - Curves.easeOutCubic.transform(t);
          final fade =
              const Interval(0, .54, curve: Curves.easeOut).transform(t);
          return Opacity(
            opacity: fade,
            child: Transform.translate(
              offset: Offset(0, 56 * remaining),
              child: Transform.scale(
                scale: 1 - .09 * remaining,
                alignment: Alignment.bottomCenter,
                child: ClipRRect(
                  key: const ValueKey('dashboard-entrance'),
                  clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
                  borderRadius: BorderRadius.circular(36 * remaining),
                  child: dashboard,
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
