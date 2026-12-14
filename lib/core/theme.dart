import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF2D2D2D);
  static const Color accent = Color(0xFFFFFFFF);
  static const Color headingDark = Color(0xFFFFFFFF);
  static const Color subtext = Color(0xFF888888);
  static const Color bg = Color(0xFF121212);
  static const Color gridLines = Color(0xFF2D2D2D);
  static const Color surface = Color(0xFF1C1C1C);
  static const Color border = Color(0x3DFFFFFF);

  static const List<Color> regionPalette = [
    Color(0xFFE53935),
    Color(0xFFFF9800),
    Color(0xFFFFEB3B),
    Color(0xFF00897B),
    Color(0xFF2E7D32),
    Color(0xFF00BCD4),
    Color(0xFF2196F3),
    Color(0xFF3F51B5),
    Color(0xFF9C27B0),
    Color(0xFFE91E63),
    Color(0xFF795548),
    Color(0xFF607D8B),
  ];
}

class _NoTransitionBuilder extends PageTransitionsBuilder {
  const _NoTransitionBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

class AppTheme {
  AppTheme._();

  static const _noTransitionTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _NoTransitionBuilder(),
      TargetPlatform.iOS: _NoTransitionBuilder(),
      TargetPlatform.linux: _NoTransitionBuilder(),
      TargetPlatform.macOS: _NoTransitionBuilder(),
      TargetPlatform.windows: _NoTransitionBuilder(),
      TargetPlatform.fuchsia: _NoTransitionBuilder(),
    },
  );

  static final ThemeData obsidian = ThemeData(
    pageTransitionsTheme: _noTransitionTheme,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: AppColors.headingDark),
    ),
    dividerTheme: DividerThemeData(color: AppColors.border, thickness: 1),
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontSize: 40, color: AppColors.headingDark),
      displayMedium: TextStyle(fontSize: 32, color: AppColors.headingDark),
      displaySmall: TextStyle(fontSize: 26, color: AppColors.headingDark),
      headlineLarge: TextStyle(fontSize: 24, color: AppColors.headingDark),
      headlineMedium: TextStyle(fontSize: 21, color: AppColors.headingDark),
      headlineSmall: TextStyle(fontSize: 18, color: AppColors.headingDark),
      titleLarge: TextStyle(fontSize: 16, color: AppColors.headingDark),
      titleMedium: TextStyle(fontSize: 14, color: AppColors.headingDark),
      titleSmall: TextStyle(fontSize: 13, color: AppColors.headingDark),
      bodyLarge: TextStyle(fontSize: 13, color: AppColors.headingDark),
      bodyMedium: TextStyle(fontSize: 12, color: AppColors.subtext),
      bodySmall: TextStyle(fontSize: 10, color: AppColors.subtext),
      labelLarge: TextStyle(fontSize: 13, color: AppColors.headingDark),
      labelMedium: TextStyle(fontSize: 11, color: AppColors.headingDark),
      labelSmall: TextStyle(fontSize: 9, color: AppColors.headingDark),
    ),
  );
}
