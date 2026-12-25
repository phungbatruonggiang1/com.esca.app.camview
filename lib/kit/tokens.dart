// Colour tokens of the ESCA design (Dark and Light), named as in the design
// canvas so a screen and its artboard can be compared token by token.
//
// Values are copied from the artboards' `.t-dark` and `.t-light` rules.
// Change them there first, then here.

import 'package:flutter/material.dart';

enum EscaThemeMode { dark, light }

@immutable
class EscaTokens extends ThemeExtension<EscaTokens> {
  const EscaTokens({
    required this.mode,
    required this.ground,
    required this.screen,
    required this.rail,
    required this.card,
    required this.tile,
    required this.tile2,
    required this.chip,
    required this.chip2,
    required this.line,
    required this.line2,
    required this.line3,
    required this.bar,
    required this.dim,
    required this.sel,
    required this.selline,
    required this.voicebg,
    required this.critbg,
    required this.text,
    required this.text2,
    required this.text3,
    required this.muted,
    required this.tblue,
    required this.tteal,
    required this.tviolet,
    required this.tamber,
    required this.tgreen,
    required this.okbg,
    required this.okt,
    required this.wabg,
    required this.wat,
    required this.crbg,
    required this.crt,
    required this.blbg,
    required this.blt,
    required this.vit,
    required this.tet,
    required this.l2bg,
    required this.l2t,
    required this.selt,
    required this.blue2,
    required this.primary,
    required this.paper,
    required this.tile3,
    required this.dimgrid,
    required this.selteal,
    required this.warnline,
    required this.critline,
    required this.critt,
    required this.critt2,
    required this.crittitle,
    required this.tviolet2,
    required this.mebg,
  });

  final EscaThemeMode mode;
  final Color ground, screen, rail, card, tile, tile2, chip, chip2;
  final Color line, line2, line3, bar, dim, sel, selline, voicebg, critbg;
  final Color text, text2, text3, muted;
  final Color tblue, tteal, tviolet, tamber, tgreen;
  final Color okbg, okt, wabg, wat, crbg, crt, blbg, blt, vit, tet, l2bg, l2t, selt, blue2;
  final Color primary, paper;
  final Color tile3, dimgrid, selteal, warnline, critline, critt, critt2, crittitle, tviolet2, mebg;

  /// Assistant violet used on the voice button in both themes.
  Color get assistant => const Color(0xFF5B3FA8);

  /// Status-bar indicator colours (fixed in both themes in the design).
  Color get indicatorOk => const Color(0xFF5CC08A);
  Color get indicatorWarn => const Color(0xFFE5A93B);
  Color get indicatorCritical => const Color(0xFFF06A55);

  /// Detection boxes: teal for objects, amber for a warning (`.bx`, `.bx.w`).
  Color get boxObject => const Color(0xFF4FC1B4);
  Color get boxWarn => const Color(0xFFE5A93B);

  /// The camera area is dark in both themes (`.cam`).
  Color get camGround => const Color(0xFF0D1317);
  Color get camGrid => const Color(0xFF18222A);

  /// Text on a selected tab or rail item (`.tb.on`, `.ri.on`).
  Color get selectedText => mode == EscaThemeMode.dark ? Colors.white : text;

  bool get isDark => mode == EscaThemeMode.dark;

  static const dark = EscaTokens(
    mode: EscaThemeMode.dark,
    ground: Color(0xFF0B0F12),
    screen: Color(0xFF11171C),
    rail: Color(0xFF151D23),
    card: Color(0xFF182129),
    tile: Color(0xFF1C262E),
    tile2: Color(0xFF1F2A33),
    chip: Color(0xFF22303B),
    chip2: Color(0xFF2E3D49),
    line: Color(0xFF24313B),
    line2: Color(0xFF2A3741),
    line3: Color(0xFF3B4B57),
    bar: Color(0xFF0A0E11),
    dim: Color(0xFF141B21),
    sel: Color(0xFF16263A),
    selline: Color(0xFF24425E),
    voicebg: Color(0xFF120F1C),
    critbg: Color(0xFF1A0E0C),
    text: Color(0xFFE8EEF2),
    text2: Color(0xFFC9D3DB),
    text3: Color(0xFFA9B6C1),
    muted: Color(0xFF8FA0AD),
    tblue: Color(0xFF1D3A57),
    tteal: Color(0xFF183B3A),
    tviolet: Color(0xFF33264F),
    tamber: Color(0xFF43301A),
    tgreen: Color(0xFF1E3A26),
    okbg: Color(0xFF17331F),
    okt: Color(0xFF7FD6A3),
    wabg: Color(0xFF3A2E12),
    wat: Color(0xFFF2C46B),
    crbg: Color(0xFF3B1A15),
    crt: Color(0xFFFF9C8A),
    blbg: Color(0xFF16314A),
    blt: Color(0xFFA9D2F5),
    vit: Color(0xFFC9B8F5),
    tet: Color(0xFF7FD6C8),
    l2bg: Color(0xFF4A2A10),
    l2t: Color(0xFFFFC27A),
    selt: Color(0xFFCFE6FA),
    blue2: Color(0xFF8CC4F2),
    primary: Color(0xFF3D8FD6),
    paper: Color(0xFFE8EEF2),
    tile3: Color(0xFF1E2A33),
    dimgrid: Color(0xFF1A232A),
    selteal: Color(0xFF16292A),
    warnline: Color(0xFF5A4214),
    critline: Color(0xFF5A2A22),
    critt: Color(0xFFE8C8C2),
    critt2: Color(0xFFB99A94),
    crittitle: Color(0xFFFFB4A6),
    tviolet2: Color(0xFF2E2450),
    mebg: Color(0xFF2B5E8F),
  );

  static const light = EscaTokens(
    mode: EscaThemeMode.light,
    ground: Color(0xFFE4E9ED),
    screen: Color(0xFFF5F7F9),
    rail: Color(0xFFECF0F3),
    card: Color(0xFFFFFFFF),
    tile: Color(0xFFF0F3F6),
    tile2: Color(0xFFE8EDF1),
    chip: Color(0xFFE4EAEF),
    chip2: Color(0xFFD9E1E7),
    line: Color(0xFFDCE3E8),
    line2: Color(0xFFCDD6DD),
    line3: Color(0xFFB8C3CC),
    bar: Color(0xFFFFFFFF),
    dim: Color(0xFFE9EEF2),
    sel: Color(0xFFE3EEF9),
    selline: Color(0xFFB9D4EE),
    voicebg: Color(0xFFF3F0FA),
    critbg: Color(0xFFFFF0EC),
    text: Color(0xFF14202A),
    text2: Color(0xFF33424E),
    text3: Color(0xFF4A5A67),
    muted: Color(0xFF5B6B78),
    tblue: Color(0xFFDCEBF8),
    tteal: Color(0xFFD9F1EE),
    tviolet: Color(0xFFE9E2F8),
    tamber: Color(0xFFFBEBD3),
    tgreen: Color(0xFFDDF2E3),
    okbg: Color(0xFFDDF2E5),
    okt: Color(0xFF1E6B3E),
    wabg: Color(0xFFFBEFD6),
    wat: Color(0xFF8A5A00),
    crbg: Color(0xFFFBE3DE),
    crt: Color(0xFFA93222),
    blbg: Color(0xFFDCEBF8),
    blt: Color(0xFF1F5E99),
    vit: Color(0xFF5B3FA8),
    tet: Color(0xFF146B62),
    l2bg: Color(0xFFFDE7CF),
    l2t: Color(0xFF8A4A00),
    selt: Color(0xFF1F5E99),
    blue2: Color(0xFF2B78C0),
    primary: Color(0xFF2B78C0),
    paper: Color(0xFFF1F4F7),
    tile3: Color(0xFFEEF3F7),
    dimgrid: Color(0xFFDDE4EA),
    selteal: Color(0xFFE1F3F1),
    warnline: Color(0xFFF0D9A8),
    critline: Color(0xFFF2C2B8),
    critt: Color(0xFF7A2A1E),
    critt2: Color(0xFF8E5248),
    crittitle: Color(0xFFB3261E),
    tviolet2: Color(0xFFE6DEF7),
    mebg: Color(0xFF2B78C0),
  );

  static EscaTokens of(BuildContext context) =>
      Theme.of(context).extension<EscaTokens>() ?? EscaTokens.dark;

  @override
  EscaTokens copyWith() => this;

  @override
  EscaTokens lerp(EscaTokens? other, double t) => t < 0.5 || other == null ? this : other;
}
