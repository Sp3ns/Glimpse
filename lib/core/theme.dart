import 'package:flutter/material.dart';

/// Official Glimpse palette. Every colour in the app comes from here.
///
/// The product uses one modern dark theme: midnight backgrounds, navy
/// surfaces, purple cards and a magenta-to-pink accent family.
class AppColors {
  // ---- Surfaces ------------------------------------------------------------
  static const Color midnightBlack = Color(0xFF101019); // primary background
  static const Color deepNavy = Color(0xFF191827); // navigation bars and surfaces
  static const Color darkPurple = Color(0xFF29243D); // cards and input fields
  static const Color surfaceRaised = Color(0xFF332C4A); // placeholders, elevated chips

  // ---- Accents -------------------------------------------------------------
  static const Color vibrantMagenta = Color(0xFFD946A6); // primary accent
  static const Color royalPurple = Color(0xFF9333EA); // secondary accent
  static const Color softPink = Color(0xFFF472B6); // highlights

  // ---- Text ----------------------------------------------------------------
  static const Color offWhite = Color(0xFFF8FAFC); // primary text
  static const Color mutedLavender = Color(0xFFB8B5C9); // secondary text

  // ---- Supporting tones ----------------------------------------------------
  static const Color border = Color(0xFF3A3350);
  static const Color borderStrong = Color(0xFF544A70);
  static const Color plum = Color(0xFF3A2450); // primary container
  static const Color roseTint = Color(0xFF43223C); // tertiary container

  // ---- Semantic ------------------------------------------------------------
  static const Color error = Color(0xFFFB7185);
  static const Color errorTint = Color(0xFF3B1D2B);
  static const Color errorText = Color(0xFFFFC2CC);
  static const Color success = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFFBBF24);

  // ---- Gradients -----------------------------------------------------------
  /// Purple-to-magenta brand gradient used for the logo, the auth panel and
  /// the Upload action.
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [royalPurple, vibrantMagenta],
  );

  /// Quiet purple wash for large surfaces such as the auth backdrop.
  static const LinearGradient surfaceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B2440), Color(0xFF1B1829)],
  );

  /// Deeper purple-to-magenta used behind white copy (auth brand panel).
  static const LinearGradient panelGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4C1D95), royalPurple, Color(0xFFBE2D93)],
  );
}

/// Spacing scale (8pt grid) used across screens.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

/// Shared corner radii.
abstract final class AppRadius {
  static const double xs = 10;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 28;
}

class AppTheme {
  /// The app's single theme: a modern dark theme with a purple/magenta accent.
  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.vibrantMagenta,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.vibrantMagenta,
      onPrimary: AppColors.offWhite,
      primaryContainer: AppColors.plum,
      onPrimaryContainer: AppColors.softPink,
      secondary: AppColors.royalPurple,
      onSecondary: AppColors.offWhite,
      secondaryContainer: AppColors.darkPurple,
      onSecondaryContainer: AppColors.offWhite,
      tertiary: AppColors.softPink,
      onTertiary: AppColors.midnightBlack,
      tertiaryContainer: AppColors.roseTint,
      onTertiaryContainer: AppColors.softPink,
      surface: AppColors.darkPurple,
      onSurface: AppColors.offWhite,
      onSurfaceVariant: AppColors.mutedLavender,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: AppColors.midnightBlack,
      surfaceContainerLow: AppColors.deepNavy,
      surfaceContainer: AppColors.deepNavy,
      surfaceContainerHigh: AppColors.darkPurple,
      surfaceContainerHighest: AppColors.surfaceRaised,
      outline: AppColors.mutedLavender,
      outlineVariant: AppColors.border,
      error: AppColors.error,
      onError: AppColors.midnightBlack,
      errorContainer: AppColors.errorTint,
      onErrorContainer: AppColors.errorText,
      inverseSurface: AppColors.offWhite,
      onInverseSurface: AppColors.midnightBlack,
      inversePrimary: AppColors.royalPurple,
      shadow: Colors.black,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final applied = base.textTheme.apply(bodyColor: AppColors.offWhite, displayColor: AppColors.offWhite);

    // A deliberate type scale: heavy headings, comfortable body text with room
    // to breathe, small caps-like labels. Sizes stay readable at 320dp wide.
    final text = applied.copyWith(
      displaySmall: applied.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.2, height: 1.08),
      headlineMedium: applied.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.8),
      headlineSmall: applied.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
      titleLarge: applied.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleMedium: applied.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: applied.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: applied.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: applied.bodyMedium?.copyWith(height: 1.45),
      bodySmall: applied.bodySmall?.copyWith(height: 1.4),
      labelLarge: applied.labelLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.1),
      labelMedium: applied.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    );

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.midnightBlack,
      canvasColor: AppColors.midnightBlack,
      textTheme: text,
      primaryTextTheme: text,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      splashColor: AppColors.vibrantMagenta.withValues(alpha: 0.10),
      highlightColor: AppColors.vibrantMagenta.withValues(alpha: 0.06),
      hoverColor: AppColors.vibrantMagenta.withValues(alpha: 0.05),
      iconTheme: const IconThemeData(color: AppColors.offWhite),
      primaryIconTheme: const IconThemeData(color: AppColors.offWhite),

      // ---- App bars -------------------------------------------------------------------
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.midnightBlack,
        foregroundColor: AppColors.offWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 16,
        iconTheme: const IconThemeData(color: AppColors.offWhite, size: 24),
        actionsIconTheme: const IconThemeData(color: AppColors.offWhite, size: 24),
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.offWhite, fontSize: 20),
      ),

      // ---- Inputs ---------------------------------------------------------------------
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkPurple,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        hintStyle: const TextStyle(color: AppColors.mutedLavender),
        labelStyle: const TextStyle(color: AppColors.mutedLavender),
        floatingLabelStyle: const TextStyle(color: AppColors.softPink, fontWeight: FontWeight.w600),
        helperStyle: const TextStyle(color: AppColors.mutedLavender, fontSize: 12),
        counterStyle: const TextStyle(color: AppColors.mutedLavender, fontSize: 12),
        helperMaxLines: 2,
        errorMaxLines: 2,
        errorStyle: const TextStyle(color: AppColors.error, fontSize: 12),
        prefixIconColor: AppColors.mutedLavender,
        suffixIconColor: AppColors.mutedLavender,
        prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        suffixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        border: border(AppColors.borderStrong),
        enabledBorder: border(AppColors.borderStrong),
        disabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.softPink, 1.8),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 1.8),
      ),

      // ---- Buttons --------------------------------------------------------------------
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Royal purple keeps off-white label text above WCAG AA (5.2:1);
          // magenta stays the accent for icons, selection and the Upload FAB.
          backgroundColor: AppColors.royalPurple,
          foregroundColor: AppColors.offWhite,
          disabledBackgroundColor: AppColors.darkPurple,
          disabledForegroundColor: AppColors.mutedLavender,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          elevation: 0,
          shadowColor: AppColors.royalPurple.withValues(alpha: 0.5),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: 0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.softPink,
          side: const BorderSide(color: AppColors.borderStrong, width: 1.4),
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.softPink,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),

      // ---- Selection controls ---------------------------------------------------------
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.darkPurple,
        selectedColor: AppColors.royalPurple,
        disabledColor: AppColors.deepNavy,
        side: const BorderSide(color: AppColors.border, width: 1),
        labelStyle: const TextStyle(color: AppColors.offWhite, fontWeight: FontWeight.w600, fontSize: 13),
        secondaryLabelStyle: const TextStyle(color: AppColors.offWhite, fontWeight: FontWeight.w700, fontSize: 13),
        iconTheme: const IconThemeData(color: AppColors.offWhite, size: 18),
        checkmarkColor: AppColors.offWhite,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.offWhite : AppColors.mutedLavender),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.vibrantMagenta : AppColors.darkPurple),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.vibrantMagenta : AppColors.border),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.vibrantMagenta : null),
        checkColor: const WidgetStatePropertyAll(AppColors.midnightBlack),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? AppColors.royalPurple : AppColors.darkPurple),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? AppColors.offWhite : AppColors.mutedLavender),
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.border, width: 1.2)),
        ),
      ),

      // ---- Navigation -----------------------------------------------------------------
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.deepNavy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: AppColors.darkPurple,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelPadding: EdgeInsets.zero,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? AppColors.softPink : AppColors.mutedLavender, size: 24)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            letterSpacing: 0.1,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? AppColors.softPink : AppColors.mutedLavender)),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColors.deepNavy,
        indicatorColor: AppColors.darkPurple,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        selectedIconTheme: IconThemeData(color: AppColors.softPink),
        unselectedIconTheme: IconThemeData(color: AppColors.mutedLavender),
        selectedLabelTextStyle: TextStyle(color: AppColors.softPink, fontWeight: FontWeight.w700),
        unselectedLabelTextStyle: TextStyle(color: AppColors.mutedLavender, fontWeight: FontWeight.w600),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.softPink,
        unselectedLabelColor: AppColors.mutedLavender,
        indicatorColor: AppColors.vibrantMagenta,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: 0.1),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        overlayColor: WidgetStateProperty.all(AppColors.vibrantMagenta.withValues(alpha: 0.08)),
      ),

      // ---- Surfaces -------------------------------------------------------------------
      cardTheme: CardThemeData(
        color: AppColors.darkPurple,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.mutedLavender,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: AppColors.offWhite),
        subtitleTextStyle: text.bodySmall?.copyWith(color: AppColors.mutedLavender),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.deepNavy,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: AppColors.border),
        ),
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.offWhite),
        contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.mutedLavender, height: 1.45),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.deepNavy,
        modalBackgroundColor: AppColors.deepNavy,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.borderStrong,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.deepNavy,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border),
        ),
        textStyle: text.bodyMedium,
      ),

      // ---- Feedback -------------------------------------------------------------------
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.darkPurple,
        contentTextStyle: const TextStyle(color: AppColors.offWhite, fontWeight: FontWeight.w500),
        actionTextColor: AppColors.softPink,
        elevation: 8,
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.vibrantMagenta,
        linearTrackColor: AppColors.darkPurple,
        circularTrackColor: AppColors.darkPurple,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.vibrantMagenta,
        foregroundColor: AppColors.offWhite,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.darkPurple,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        textStyle: const TextStyle(color: AppColors.offWhite, fontSize: 12),
        waitDuration: const Duration(milliseconds: 400),
      ),
      badgeTheme: const BadgeThemeData(backgroundColor: AppColors.vibrantMagenta, textColor: AppColors.midnightBlack),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.softPink,
        selectionColor: AppColors.vibrantMagenta.withValues(alpha: 0.35),
        selectionHandleColor: AppColors.softPink,
      ),
    );
  }
}
