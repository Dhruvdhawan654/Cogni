import 'package:flutter/material.dart';

/// Responsive layout helper.
/// Breakpoints: mobile < 600, tablet < 1024, desktop >= 1024.
class Responsive {
  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < 600;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return w >= 600 && w < 1024;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= 1024;

  /// Returns a value based on screen size.
  static T value<T>(BuildContext context,
      {required T mobile, T? tablet, T? desktop}) {
    if (isDesktop(context)) return desktop ?? tablet ?? mobile;
    if (isTablet(context)) return tablet ?? mobile;
    return mobile;
  }

  /// Max content width for centering on wide screens.
  static double contentWidth(BuildContext context) {
    if (isDesktop(context)) return 900;
    if (isTablet(context)) return 700;
    return double.infinity;
  }

  /// Horizontal padding that scales with screen.
  static double horizontalPadding(BuildContext context) {
    if (isDesktop(context)) return 48;
    if (isTablet(context)) return 32;
    return 20;
  }

  /// Game grid cross-axis count.
  static int gameGridColumns(BuildContext context) {
    if (isDesktop(context)) return 4;
    if (isTablet(context)) return 3;
    return 2;
  }

  /// Card grid cross-axis count for card matching game.
  static int cardMatchColumns(BuildContext context, int totalCards) {
    if (isDesktop(context)) return 6;
    if (isTablet(context)) return 5;
    return totalCards <= 12 ? 3 : 4;
  }
}

/// Wraps child in a centered, max-width container for wide screens.
class ResponsiveCenter extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const ResponsiveCenter({super.key, required this.child, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? Responsive.contentWidth(context),
        ),
        child: child,
      ),
    );
  }
}
