// The ESCA look for the DX-U2100: Dark and Light themes built from the
// design tokens in tokens.dart.
//
// lib/kit/ is copied into every ESCA Flutter application (see the README);
// change it here, then copy it to the others.

import 'package:flutter/material.dart';

import 'tokens.dart';

export 'tokens.dart';

/// Bundled so the board and the development host draw the same thing.
const kEscaFontFamily = 'BeVietnamPro';

ThemeData escaTheme(EscaTokens t) {
  final dark = t.mode == EscaThemeMode.dark;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: t.primary,
    onPrimary: Colors.white,
    secondary: t.tet,
    onSecondary: t.text,
    error: t.crt,
    onError: Colors.white,
    surface: t.card,
    onSurface: t.text,
    outline: t.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: scheme.brightness,
    colorScheme: scheme,
    fontFamily: kEscaFontFamily,
    scaffoldBackgroundColor: t.screen,
    extensions: [t],
  );
  final text = base.textTheme.apply(bodyColor: t.text, displayColor: t.text);
  return base.copyWith(
    textTheme: text,
    dividerColor: t.line,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : t.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.primary : t.chip),
      trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.primary : t.line3),
    ),
  );
}

/// Where the theme comes from. On the board this is the `ui.theme`
/// preference of esca-settingsd; `ESCA_THEME` overrides it for testing.
EscaTokens tokensFor(String? name) => name == 'light' ? EscaTokens.light : EscaTokens.dark;
