import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// BickySync "signal desk" design system.
///
/// Warm graphite surfaces, lime signal accent, editorial display type and a
/// legible hyperlegible body face. Technical values use a mono face so they
/// read like instrument output rather than decoration.
class AppTheme {
  AppTheme._();

  static const String displayFamily = 'Bricolage';
  static const String bodyFamily = 'Atkinson';
  static const String monoFamily = 'JetBrains Mono';

  // Core palette
  static const Color bg = Color(0xFF0B100E);
  static const Color surface = Color(0xFF131A17);
  static const Color surfaceElevated = Color(0xFF1A231F);
  static const Color surfaceHighest = Color(0xFF22302A);
  static const Color border = Color(0xFF2A3832);
  static const Color borderStrong = Color(0xFF3E5048);
  static const Color textPrimary = Color(0xFFF2EFE4);
  static const Color textSecondary = Color(0xFFA4B1A8);
  static const Color textMuted = Color(0xFF75847B);

  // Signal colors
  static const Color accent = Color(0xFFD3F36B); // lime signal
  static const Color accentInk = Color(0xFF172000);
  static const Color accentCyan = Color(0xFF86D8D0); // info / relay
  static const Color warning = Color(0xFFF3B75A);
  static const Color danger = Color(0xFFFF7F6E);
  static const Color successSoft = Color(0xFFB7D96A);

  static const Color onAccent = accentInk;

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: accent,
      onPrimary: accentInk,
      primaryContainer: Color(0xFF2C3A12),
      onPrimaryContainer: Color(0xFFE6F9B2),
      secondary: accentCyan,
      onSecondary: Color(0xFF052B28),
      secondaryContainer: Color(0xFF1C3733),
      onSecondaryContainer: Color(0xFFCDEFEA),
      tertiary: warning,
      onTertiary: Color(0xFF3A2600),
      tertiaryContainer: Color(0xFF3E2E12),
      onTertiaryContainer: Color(0xFFFFE3BA),
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      surfaceContainerLowest: bg,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceElevated,
      surfaceContainerHigh: surfaceHighest,
      surfaceContainerHighest: Color(0xFF2A3932),
      outline: borderStrong,
      outlineVariant: border,
      error: danger,
      onError: Color(0xFF310703),
      errorContainer: Color(0xFF4A1711),
      onErrorContainer: Color(0xFFFFDAD4),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: textPrimary,
      onInverseSurface: Color(0xFF101713),
      inversePrimary: Color(0xFF4B650D),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: bodyFamily,
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final textTheme = base.textTheme
        .apply(
          fontFamily: bodyFamily,
          bodyColor: textPrimary,
          displayColor: textPrimary,
        )
        .copyWith(
          displayLarge: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 54,
            height: 0.98,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.8,
            color: textPrimary,
          ),
          displayMedium: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 42,
            height: 1.0,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.2,
            color: textPrimary,
          ),
          displaySmall: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 34,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: textPrimary,
          ),
          headlineLarge: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 30,
            height: 1.08,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: textPrimary,
          ),
          headlineMedium: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 26,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: textPrimary,
          ),
          headlineSmall: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 22,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: textPrimary,
          ),
          titleLarge: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 20,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
            color: textPrimary,
          ),
          titleMedium: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
          titleSmall: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
          bodyLarge: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 16,
            height: 1.5,
            fontWeight: FontWeight.w400,
            color: textPrimary,
          ),
          bodyMedium: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: textPrimary,
          ),
          bodySmall: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 12.5,
            height: 1.4,
            fontWeight: FontWeight.w400,
            color: textSecondary,
          ),
          labelLarge: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 14,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
          labelMedium: const TextStyle(
            fontFamily: bodyFamily,
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
          labelSmall: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        );

    final roundedCard = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: border),
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: const IconThemeData(color: textSecondary, size: 22),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: roundedCard,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        iconTheme: IconThemeData(color: textPrimary),
        actionsIconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          fontFamily: displayFamily,
          color: textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: accent,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: bodyFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? textPrimary : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? accentInk : textSecondary,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        selectedIconTheme: const IconThemeData(color: accentInk, size: 22),
        unselectedIconTheme: const IconThemeData(color: textSecondary, size: 22),
        selectedLabelTextStyle: const TextStyle(
          color: textPrimary,
          fontFamily: bodyFamily,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        unselectedLabelTextStyle: const TextStyle(
          color: textSecondary,
          fontFamily: bodyFamily,
          fontSize: 12.5,
        ),
        indicatorColor: accent,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        useIndicator: true,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
        hintStyle: const TextStyle(color: textMuted, fontSize: 14.5),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: accent, fontSize: 13),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        errorStyle: const TextStyle(color: danger, fontSize: 12),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger, width: 1.5),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return surfaceHighest;
            }
            return accent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return textMuted;
            return accentInk;
          }),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: bodyFamily,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          foregroundColor: const WidgetStatePropertyAll(textPrimary),
          side: const WidgetStatePropertyAll(
            BorderSide(color: borderStrong, width: 1),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: bodyFamily,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          foregroundColor: const WidgetStatePropertyAll(accent),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: bodyFamily,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surfaceElevated,
        selectedColor: accent.withValues(alpha: 0.16),
        disabledColor: surfaceElevated.withValues(alpha: 0.5),
        checkmarkColor: accent,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        labelStyle: const TextStyle(
          fontFamily: bodyFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: bodyFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: accent,
        ),
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: textSecondary,
        textColor: textPrimary,
        titleTextStyle: TextStyle(
          fontFamily: bodyFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: bodyFamily,
          fontSize: 12.5,
          height: 1.4,
          color: textSecondary,
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        minVerticalPadding: 10,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accentInk;
          return textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return surfaceHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return borderStrong;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: surfaceHighest,
        circularTrackColor: surfaceHighest,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFFE8E5D8),
        contentTextStyle: const TextStyle(
          color: Color(0xFF101713),
          fontFamily: bodyFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
        actionTextColor: const Color(0xFF3B520C),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE8E5D8)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: border),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: displayFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        contentTextStyle: const TextStyle(
          fontFamily: bodyFamily,
          fontSize: 14,
          height: 1.45,
          color: textSecondary,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
        textStyle: const TextStyle(
          fontFamily: bodyFamily,
          fontSize: 14,
          color: textPrimary,
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        iconColor: accent,
        collapsedIconColor: textSecondary,
        textColor: textPrimary,
        collapsedTextColor: textPrimary,
        shape: Border(),
        collapsedShape: Border(),
        childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 18),
        tilePadding: EdgeInsets.symmetric(horizontal: 4),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: surfaceHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderStrong),
        ),
        textStyle: const TextStyle(
          color: textPrimary,
          fontFamily: bodyFamily,
          fontSize: 12,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.28),
        selectionHandleColor: accent,
      ),
      dividerColor: border,
      highlightColor: accent.withValues(alpha: 0.08),
      splashColor: accent.withValues(alpha: 0.12),
    );
  }
}
