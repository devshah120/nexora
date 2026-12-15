import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Type scale. Inter is bundled (assets/fonts, declared in pubspec.yaml), so
/// the app looks the same offline and on every device. Weights: 400 body,
/// 500 labels, 600 headings and figures, 700 display only.
abstract final class AppText {
  static const _family = 'Inter';
  static const _tabular = [FontFeature.tabularFigures()];

  static const display = TextStyle(fontFamily: _family, fontSize: 28, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: -0.7, color: AppColors.textPrimary);
  static const title = TextStyle(fontFamily: _family, fontSize: 20, height: 1.28, fontWeight: FontWeight.w600, letterSpacing: -0.35, color: AppColors.textPrimary);
  static const headline = TextStyle(fontFamily: _family, fontSize: 16, height: 1.35, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: AppColors.textPrimary);
  static const body = TextStyle(fontFamily: _family, fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w400, letterSpacing: -0.05, color: AppColors.textPrimary);
  static const bodyStrong = TextStyle(fontFamily: _family, fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: AppColors.textPrimary);
  static const secondary = TextStyle(fontFamily: _family, fontSize: 13.5, height: 1.42, fontWeight: FontWeight.w400, color: AppColors.textSecondary);
  static const label = TextStyle(fontFamily: _family, fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: AppColors.textSecondary);
  static const caption = TextStyle(fontFamily: _family, fontSize: 12, height: 1.33, fontWeight: FontWeight.w400, color: AppColors.textTertiary);
  static const overline = TextStyle(fontFamily: _family, fontSize: 11, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: AppColors.textTertiary);

  /// Large page title (top of a tab).
  static const pageTitle = TextStyle(fontFamily: _family, fontSize: 30, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.9, color: AppColors.textPrimary);

  /// Figures: tabular so columns of money line up.
  static const hero = TextStyle(fontFamily: _family, fontSize: 32, height: 1.1, fontWeight: FontWeight.w600, letterSpacing: -1.0, color: AppColors.textPrimary, fontFeatures: _tabular);
  static const figure = TextStyle(fontFamily: _family, fontSize: 22, height: 1.15, fontWeight: FontWeight.w600, letterSpacing: -0.5, color: AppColors.textPrimary, fontFeatures: _tabular);
  static const figureSmall = TextStyle(fontFamily: _family, fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: AppColors.textPrimary, fontFeatures: _tabular);
  static const mono = TextStyle(fontFamily: _family, fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: AppColors.textSecondary, fontFeatures: _tabular);
}

abstract final class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.textOnPrimary,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.primaryPressed,
      secondary: AppColors.navy,
      onSecondary: AppColors.onNavy,
      tertiary: AppColors.accent,
      onTertiary: Colors.white,
      error: AppColors.danger,
      onError: Colors.white,
      errorContainer: AppColors.dangerBg,
      onErrorContainer: AppColors.danger,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.border,
      outlineVariant: AppColors.divider,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.surfaceMuted,
      surfaceContainer: AppColors.canvas,
      surfaceContainerHigh: AppColors.neutralBg,
      surfaceContainerHighest: AppColors.surfaceSunken,
      inverseSurface: AppColors.navy,
      onInverseSurface: AppColors.onNavy,
      shadow: Color(0xFF101828),
      scrim: AppColors.scrim,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Inter', splashFactory: InkRipple.splashFactory);

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: AppRadius.control, borderSide: BorderSide(color: c, width: w));

    // Soft indigo press/hover layers instead of Material's grey splash.
    final overlay = WidgetStateProperty.resolveWith<Color?>((s) {
      if (s.contains(WidgetState.pressed)) return AppColors.primary.withValues(alpha: 0.10);
      if (s.contains(WidgetState.focused) || s.contains(WidgetState.hovered)) return AppColors.primary.withValues(alpha: 0.06);
      return null;
    });

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.canvas,
      splashColor: AppColors.primary.withValues(alpha: 0.06),
      highlightColor: AppColors.primary.withValues(alpha: 0.04),
      hoverColor: AppColors.primary.withValues(alpha: 0.04),
      focusColor: AppColors.primary.withValues(alpha: 0.10),
      textTheme: base.textTheme.copyWith(
        displaySmall: AppText.display,
        headlineMedium: AppText.pageTitle,
        titleLarge: AppText.title,
        titleMedium: AppText.headline,
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.secondary,
        labelLarge: AppText.bodyStrong,
        labelMedium: AppText.label,
        labelSmall: AppText.caption,
      ),
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: AppIconSize.md),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: AppSpace.gutter,
        toolbarHeight: 56,
        titleTextStyle: AppText.headline,
        iconTheme: IconThemeData(color: AppColors.textPrimary, size: AppIconSize.lg),
        actionsIconTheme: IconThemeData(color: AppColors.textSecondary, size: AppIconSize.md),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: AppColors.canvas,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1, space: 1),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.card, side: BorderSide(color: AppColors.border)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
        labelStyle: AppText.label,
        floatingLabelStyle: AppText.label.copyWith(color: AppColors.primary),
        helperStyle: AppText.caption,
        errorStyle: AppText.caption.copyWith(color: AppColors.danger, fontWeight: FontWeight.w500),
        prefixIconColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.focused) ? AppColors.primary : AppColors.textTertiary),
        suffixIconColor: AppColors.textTertiary,
        border: border(AppColors.borderStrong),
        enabledBorder: border(AppColors.borderStrong),
        focusedBorder: border(AppColors.primary, 1.6),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 1.6),
        disabledBorder: border(AppColors.border),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: 0.18),
        selectionHandleColor: AppColors.primary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.surfaceSunken,
          disabledForegroundColor: AppColors.textTertiary,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
          textStyle: AppText.bodyStrong,
          elevation: 0,
        ).copyWith(overlayColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.pressed) ? Colors.black.withValues(alpha: 0.12) : null)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          side: const BorderSide(color: AppColors.borderStrong),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
          textStyle: AppText.bodyStrong,
          backgroundColor: AppColors.surface,
        ).copyWith(overlayColor: overlay),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
          textStyle: AppText.bodyStrong,
        ).copyWith(overlayColor: overlay),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.textSecondary, minimumSize: const Size(44, 44), iconSize: AppIconSize.md).copyWith(overlayColor: overlay),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        extendedTextStyle: AppText.bodyStrong,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.navy,
        side: const BorderSide(color: AppColors.border),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.chip),
        labelStyle: AppText.label.copyWith(color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.onNavy : AppColors.textPrimary)),
        secondaryLabelStyle: AppText.label.copyWith(color: AppColors.onNavy),
        iconTheme: const IconThemeData(color: AppColors.textSecondary, size: AppIconSize.sm),
        deleteIconColor: AppColors.textTertiary,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        showCheckmark: false,
        pressElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primarySoft,
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppText.caption.copyWith(
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? AppColors.textPrimary : AppColors.textTertiary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(size: AppIconSize.lg, color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textTertiary),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: AppColors.scrim,
        showDragHandle: true,
        dragHandleColor: AppColors.borderStrong,
        dragHandleSize: Size(36, 4),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.xl))),
        titleTextStyle: AppText.title,
        contentTextStyle: AppText.secondary,
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Color(0x33101828),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.card, side: BorderSide(color: AppColors.border)),
        textStyle: AppText.body,
        labelTextStyle: WidgetStatePropertyAll(AppText.body),
        menuPadding: EdgeInsets.symmetric(vertical: AppSpace.xs),
      ),
      menuTheme: const MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(AppColors.surface),
          surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadius.card, side: BorderSide(color: AppColors.border))),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
        elevation: 0,
        contentTextStyle: AppText.body.copyWith(color: AppColors.onNavy),
        actionTextColor: AppColors.primaryBorder,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
        insetPadding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.md),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.textPrimary,
        unselectedLabelColor: AppColors.textTertiary,
        labelStyle: AppText.label.copyWith(fontWeight: FontWeight.w600),
        unselectedLabelStyle: AppText.label,
        indicator: const UnderlineTabIndicator(
          borderSide: BorderSide(color: AppColors.primary, width: 2.2),
          borderRadius: BorderRadius.vertical(top: Radius.circular(2)),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: AppColors.divider,
        tabAlignment: TabAlignment.start,
        overlayColor: overlay,
        splashFactory: InkRipple.splashFactory,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary, linearTrackColor: AppColors.primarySoft, circularTrackColor: Colors.transparent),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.surface),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.borderStrong),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        thumbIcon: WidgetStateProperty.all(null),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : Colors.transparent),
        side: const BorderSide(color: AppColors.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.borderStrong)),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
        iconColor: AppColors.textSecondary,
        titleTextStyle: AppText.body,
        subtitleTextStyle: AppText.secondary,
        minVerticalPadding: 10,
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: AppColors.textSecondary,
        collapsedIconColor: AppColors.textTertiary,
        shape: Border(),
        collapsedShape: Border(),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: const BoxDecoration(color: AppColors.navy, borderRadius: AppRadius.control),
        textStyle: AppText.caption.copyWith(color: AppColors.onNavy),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      badgeTheme: const BadgeThemeData(backgroundColor: AppColors.danger, textColor: Colors.white, smallSize: 7),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.xl))),
        headerBackgroundColor: AppColors.surface,
        headerForegroundColor: AppColors.textPrimary,
        headerHeadlineStyle: AppText.display,
        headerHelpStyle: AppText.overline,
        dividerColor: AppColors.divider,
        weekdayStyle: AppText.caption.copyWith(fontWeight: FontWeight.w600),
        dayStyle: AppText.body,
        todayForegroundColor: const WidgetStatePropertyAll(AppColors.primary),
        todayBorder: const BorderSide(color: AppColors.primary),
        rangeSelectionBackgroundColor: AppColors.primarySoft,
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: AppColors.primary),
      ),
      timePickerTheme: const TimePickerThemeData(
        backgroundColor: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.xl))),
        dialBackgroundColor: AppColors.surfaceSunken,
        hourMinuteColor: AppColors.surfaceSunken,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: AppColors.surface,
          selectedBackgroundColor: AppColors.navy,
          selectedForegroundColor: AppColors.onNavy,
          foregroundColor: AppColors.textSecondary,
          side: const BorderSide(color: AppColors.border),
          textStyle: AppText.label,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.control),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(thumbColor: WidgetStatePropertyAll(AppColors.textTertiary.withValues(alpha: 0.4)), radius: const Radius.circular(4)),
      pageTransitionsTheme: const PageTransitionsTheme(
        // Fade-forwards on navigation; follows the finger on Android's
        // predictive back gesture.
        builders: {TargetPlatform.android: PredictiveBackPageTransitionsBuilder(fallbackColor: AppColors.canvas)},
      ),
    );
  }
}
