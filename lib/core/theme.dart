import 'package:flutter/material.dart';

/// Official Glimpse palette. Every colour in the app comes from here.
class AppColors {
  static const Color softGray = Color(0xFFF5F6F8); // main background
  static const Color white = Color(0xFFFFFFFF); // cards, containers, surfaces
  static const Color royalBlue = Color(0xFF5269C7); // primary actions, selected items
  static const Color midnight = Color(0xFF20283D); // main text, headings
  static const Color paleBlue = Color(0xFFE2E8FA); // secondary backgrounds, selected chips
  static const Color slate = Color(0xFF8992A6); // secondary text, hints, borders, inactive icons

  /// Errors, validation warnings and destructive actions ONLY.
  static const Color error = Color(0xFFC65B5B);
  static const Color errorTint = Color(0xFFF7E6E6); // background tint for error banners
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.royalBlue).copyWith(
      brightness: Brightness.light,
      primary: AppColors.royalBlue,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.paleBlue,
      onPrimaryContainer: AppColors.midnight,
      secondary: AppColors.royalBlue,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.paleBlue,
      onSecondaryContainer: AppColors.midnight,
      tertiary: AppColors.royalBlue,
      onTertiary: AppColors.white,
      tertiaryContainer: AppColors.paleBlue,
      onTertiaryContainer: AppColors.midnight,
      surface: AppColors.white,
      onSurface: AppColors.midnight,
      onSurfaceVariant: AppColors.slate,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: AppColors.white,
      surfaceContainerLow: AppColors.white,
      surfaceContainer: AppColors.white,
      surfaceContainerHigh: AppColors.white,
      surfaceContainerHighest: AppColors.paleBlue,
      outline: AppColors.slate,
      outlineVariant: AppColors.paleBlue,
      error: AppColors.error,
      onError: AppColors.white,
      errorContainer: AppColors.errorTint,
      onErrorContainer: AppColors.midnight,
      inverseSurface: AppColors.midnight,
      onInverseSurface: AppColors.white,
      shadow: AppColors.midnight,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final applied = base.textTheme.apply(bodyColor: AppColors.midnight, displayColor: AppColors.midnight);
    final text = applied.copyWith(
      headlineSmall: applied.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
      titleLarge: applied.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: applied.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: applied.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.softGray,
      textTheme: text,
      primaryTextTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.softGray,
        foregroundColor: AppColors.midnight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.midnight),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: const TextStyle(color: AppColors.slate),
        labelStyle: const TextStyle(color: AppColors.slate),
        helperStyle: const TextStyle(color: AppColors.slate),
        errorStyle: const TextStyle(color: AppColors.error),
        prefixIconColor: AppColors.slate,
        suffixIconColor: AppColors.slate,
        border: border(AppColors.paleBlue),
        enabledBorder: border(AppColors.paleBlue),
        disabledBorder: border(AppColors.paleBlue),
        focusedBorder: border(AppColors.royalBlue, 1.8),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 1.8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.royalBlue,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.paleBlue,
          disabledForegroundColor: AppColors.slate,
          minimumSize: const Size(64, 52),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.royalBlue,
          side: const BorderSide(color: AppColors.royalBlue),
          minimumSize: const Size(64, 52),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.royalBlue),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.midnight),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.white,
        selectedColor: AppColors.paleBlue,
        disabledColor: AppColors.softGray,
        side: const BorderSide(color: AppColors.slate, width: 0.8),
        labelStyle: const TextStyle(color: AppColors.midnight, fontWeight: FontWeight.w600),
        iconTheme: const IconThemeData(color: AppColors.royalBlue),
        checkmarkColor: AppColors.royalBlue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.paleBlue,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelPadding: EdgeInsets.zero,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? AppColors.royalBlue : AppColors.slate)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? AppColors.royalBlue : AppColors.slate)),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.paleBlue,
        selectedIconTheme: IconThemeData(color: AppColors.royalBlue),
        unselectedIconTheme: IconThemeData(color: AppColors.slate),
        selectedLabelTextStyle: TextStyle(color: AppColors.royalBlue, fontWeight: FontWeight.w700),
        unselectedLabelTextStyle: TextStyle(color: AppColors.slate, fontWeight: FontWeight.w600),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.midnight,
        contentTextStyle: const TextStyle(color: AppColors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.white : AppColors.slate),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.royalBlue : AppColors.paleBlue),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.royalBlue : AppColors.slate),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.royalBlue : null),
        checkColor: const WidgetStatePropertyAll(AppColors.white),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? AppColors.paleBlue : AppColors.white),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? AppColors.royalBlue : AppColors.midnight),
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.slate, width: 0.8)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.royalBlue,
        linearTrackColor: AppColors.paleBlue,
        circularTrackColor: AppColors.paleBlue,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.paleBlue, thickness: 1),
      listTileTheme: const ListTileThemeData(iconColor: AppColors.slate),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.midnight),
        contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.midnight),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.white,
        modalBackgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.royalBlue,
        foregroundColor: AppColors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: text.bodyMedium,
      ),
    );
  }
}
