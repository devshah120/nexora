import 'package:flutter/material.dart';

/// Design tokens: the single source for colour, spacing, radius, elevation,
/// icon size and motion. Screens never hard-code a hex value or a magic
/// number; they read from here.
///
/// Palette: cool light-grey canvas, white surfaces, deep navy ink and one
/// refined indigo accent. Status colours carry meaning only (never decoration)
/// and always come with a label or icon.
abstract final class AppColors {
  // Brand: a muted indigo (5.5:1 on white, AA for text and controls).
  static const primary = Color(0xFF4F5BD5);
  static const primaryPressed = Color(0xFF4049BC);
  static const primarySoft = Color(0xFFEEF0FD);
  static const primaryBorder = Color(0xFFCED3F6);
  static const accent = Color(0xFF7A5AF8); // violet, used sparingly
  static const accentSoft = Color(0xFFF4F1FF);

  /// Deep navy for the few dark hero surfaces (dashboard headline, splash).
  static const navy = Color(0xFF0E1726);
  static const navyRaised = Color(0xFF1A2438);
  static const navyLine = Color(0xFF2A3549);
  static const onNavy = Color(0xFFF5F6FA);
  static const onNavyMuted = Color(0xFFA3ABBD);

  // Surfaces (cool slate neutrals)
  static const canvas = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF9FAFB);
  static const surfaceSunken = Color(0xFFF0F2F5);
  static const border = Color(0xFFE4E7EC);
  static const borderStrong = Color(0xFFD0D5DD);
  static const divider = Color(0xFFEEF0F3);

  /// The faint edge of a white card on the canvas.
  static const cardLine = Color(0xFFEDEFF3);

  // Text (navy ink)
  static const textPrimary = Color(0xFF0E1726);
  static const textSecondary = Color(0xFF4B5565);
  static const textTertiary = Color(0xFF7F8898);
  static const textOnPrimary = Color(0xFFFFFFFF);

  // Status (fg = text/icon, bg = soft fill, line = border)
  static const success = Color(0xFF067647);
  static const successBg = Color(0xFFECFDF3);
  static const successLine = Color(0xFFABEFC6);
  static const warning = Color(0xFFB54708);
  static const warningBg = Color(0xFFFFFAEB);
  static const warningLine = Color(0xFFFEDF89);
  static const danger = Color(0xFFB42318);
  static const dangerBg = Color(0xFFFEF3F2);
  static const dangerLine = Color(0xFFFECDCA);
  static const info = Color(0xFF175CD3);
  static const infoBg = Color(0xFFEFF8FF);
  static const infoLine = Color(0xFFB2DDFF);
  static const neutral = Color(0xFF4B5565);
  static const neutralBg = Color(0xFFF2F4F7);
  static const neutralLine = Color(0xFFE4E7EC);

  /// Categorical chart slots, in order. Muted, distinguishable without
  /// relying on red/green, and each ≥3:1 against white.
  static const chart = [Color(0xFF4F5BD5), Color(0xFF0E9384), Color(0xFFDC6803), Color(0xFF7A5AF8), Color(0xFF667085)];

  static const skeleton = Color(0xFFECEEF2);
  static const skeletonHighlight = Color(0xFFF7F8FA);
  static const scrim = Color(0x730E1726);
}

/// 4/8 spacing rhythm.
abstract final class AppSpace {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 48.0;

  /// Horizontal page gutter.
  static const gutter = 16.0;

  /// Gap between stacked sections on a scrolling page.
  static const section = 28.0;
}

abstract final class AppRadius {
  static const xs = 4.0;
  static const sm = 6.0;
  static const md = 12.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const pill = 999.0;

  static const card = BorderRadius.all(Radius.circular(lg));
  static const control = BorderRadius.all(Radius.circular(md));
  static const chip = BorderRadius.all(Radius.circular(pill));
  static const tile = BorderRadius.all(Radius.circular(md));
  static const sheet = BorderRadius.vertical(top: Radius.circular(28));
}

/// Elevation scale. Depth comes from a hairline border plus a soft, tight
/// shadow, never a heavy drop shadow.
abstract final class AppShadows {
  static const none = <BoxShadow>[];

  /// Resting cards.
  static const card = [
    BoxShadow(color: Color(0x05101828), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0A101828), blurRadius: 24, spreadRadius: -6, offset: Offset(0, 8)),
  ];

  /// Floating surfaces: the nav bar, sticky action bars, popovers.
  static const raised = [
    BoxShadow(color: Color(0x14101828), blurRadius: 32, spreadRadius: -8, offset: Offset(0, 12)),
    BoxShadow(color: Color(0x0A101828), blurRadius: 4, offset: Offset(0, 1)),
  ];

  /// Bars pinned to the bottom edge.
  static const bottomBar = [BoxShadow(color: Color(0x0D101828), blurRadius: 18, spreadRadius: -6, offset: Offset(0, -6))];

  /// The floating navy navigation pill.
  static const navBar = [BoxShadow(color: Color(0x330E1726), blurRadius: 24, spreadRadius: -6, offset: Offset(0, 10))];

  /// The navy hero card.
  static const hero = [BoxShadow(color: Color(0x2E0E1726), blurRadius: 28, spreadRadius: -10, offset: Offset(0, 14))];
}

abstract final class AppIconSize {
  static const xs = 14.0;
  static const sm = 16.0;
  static const md = 20.0;
  static const lg = 22.0;
  static const xl = 26.0;
}

abstract final class AppMotion {
  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 320);
  static const chart = Duration(milliseconds: 650);

  /// Entering / settling.
  static const curve = Curves.easeOutCubic;

  /// Material 3 "emphasized decelerate": large surfaces arriving.
  static const emphasized = Cubic(0.05, 0.7, 0.1, 1);

  /// Leaving (shorter than entering).
  static const exit = Curves.easeInCubic;

  /// Stagger between list items arriving.
  static const stagger = Duration(milliseconds: 40);

  /// True when the user asked the OS for less motion.
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d], or zero when the user asked for less motion.
  static Duration of(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;
}
