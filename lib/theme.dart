import 'package:flutter/material.dart';

/// Cores do palco.
abstract final class AppColors {
  static const stage = Color(0xFF0B0910);
  static const surface = Color(0xFF1A1426);
  static const neon = Color(0xFFFF2E88);
  static const cyan = Color(0xFF00E5FF);
  static const light = Color(0xFFF6F2FA);
  static const muted = Color(0xFFB4ABC2);
}

/// Fonte dos títulos; o resto usa Figtree.
const displayFont = 'Bricolage';

ThemeData buildTheme() {
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)));
  const padding = EdgeInsets.symmetric(horizontal: 24, vertical: 18);
  const label = TextStyle(fontFamily: 'Figtree', fontSize: 18, fontWeight: FontWeight.w800);
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.neon, brightness: Brightness.dark)
      .copyWith(
    primary: AppColors.neon,
    onPrimary: Colors.white,
    surface: AppColors.stage,
    onSurface: AppColors.light,
    secondaryContainer: AppColors.neon,
    onSecondaryContainer: Colors.white,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: AppColors.stage,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: AppColors.light),
    ),
    // Barra de rolagem larga e sempre visível, fácil de pegar com o mouse.
    scrollbarTheme: const ScrollbarThemeData(
      thumbVisibility: WidgetStatePropertyAll(true),
      trackVisibility: WidgetStatePropertyAll(true),
      thickness: WidgetStatePropertyAll(12),
      radius: Radius.circular(6),
      minThumbLength: 96,
      thumbColor: WidgetStatePropertyAll(Color(0x99FF2E88)),
      trackColor: WidgetStatePropertyAll(Color(0x22FFFFFF)),
      trackBorderColor: WidgetStatePropertyAll(Color(0x00000000)),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: shape, padding: padding, textStyle: label)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            shape: shape,
            padding: padding,
            textStyle: label,
            foregroundColor: AppColors.light,
            backgroundColor: const Color(0x55000000),
            side: const BorderSide(color: Color(0x66FFFFFF)))),
    cardTheme: const CardThemeData(color: AppColors.surface, shape: shape),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          borderSide: BorderSide(color: AppColors.cyan, width: 2)),
    ),
  );
}

/// Os itens de texto da barra do topo, todos iguais.
ButtonStyle navStyle({bool selected = false}) => TextButton.styleFrom(
      foregroundColor: selected ? Colors.white : AppColors.muted,
      textStyle: TextStyle(
          fontFamily: 'Figtree',
          fontSize: 17,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
    );

/// "Ativar" e "Atualizar": ícone e texto rosa, sem fundo nem borda.
ButtonStyle actionStyle() => navStyle().copyWith(
    foregroundColor: const WidgetStatePropertyAll(AppColors.neon));
