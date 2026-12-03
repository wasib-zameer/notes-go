import 'package:flutter/material.dart';

/// Fixed colours from the NotesGo design system.
class Ng {
  Ng._();

  // Core palette (light desk)
  static const paper = Color(0xFFFAFAF8);
  static const pencil = Color(0xFF4A4A4A);
  static const ink = Color(0xFF1A1A1A);
  static const kraft = Color(0xFFC4A77D);
  static const sand = Color(0xFFD4C4A8);
  static const rust = Color(0xFF8B4513);
  static const note = Color(0xFFFFFEF0);
  static const chip = Color(0xFFF1EBDF);
  static const danger = Color(0xFFA0361C);
  static const ok = Color(0xFF2F6B3A);
  static const body = Color(0xFF3A3A3A);
  static const tape = Color(0xBFC4A77D); // rgba(196,167,125,.75)
  static const tagBorder = Color(0xFF6B5A45);
  static const dashedLine = Color(0x401A1A1A); // rgba(26,26,26,.25)

  /// The 8 note papers. Each new note gets the next one.
  static const papers = <NotePaper>[
    NotePaper('Cream', Color(0xFFFFFEF0)),
    NotePaper('Butter', Color(0xFFFFF3C4)),
    NotePaper('Sage', Color(0xFFE4EEDA)),
    NotePaper('Peach', Color(0xFFFBE3D6)),
    NotePaper('Sky', Color(0xFFDFE9F3)),
    NotePaper('Lilac', Color(0xFFECE2F1)),
    NotePaper('Blush', Color(0xFFF8DDE3)),
    NotePaper('Mint', Color(0xFFDDF0EA)),
  ];

  /// 8 more papers for NotesGo Pro. All light tints, so ink stays readable.
  static const proPapers = <NotePaper>[
    NotePaper('Linen', Color(0xFFF3EEE3)),
    NotePaper('Honey', Color(0xFFFCE8B8)),
    NotePaper('Pistachio', Color(0xFFE6F2D0)),
    NotePaper('Coral', Color(0xFFFDDCD0)),
    NotePaper('Ice', Color(0xFFE3F1F8)),
    NotePaper('Lavender', Color(0xFFE6E1F5)),
    NotePaper('Peony', Color(0xFFF9D9EA)),
    NotePaper('Seafoam', Color(0xFFD8F1EC)),
  ];

  static bool isProPaper(Color c) => proPapers.any((p) => p.color == c);

  static Color paperColor(int index) => papers[index.abs() % papers.length].color;

  static String hex(Color c) {
    final v = c.toARGB32() & 0xFFFFFF;
    return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}

class NotePaper {
  final String name;
  final Color color;
  const NotePaper(this.name, this.color);
}

/// Colours that change between the light and the dark desk.
class NgPalette {
  final Color paper, ink, pencil, kraft, sand, rust, note, chip, scrim, danger;
  const NgPalette({
    required this.paper,
    required this.ink,
    required this.pencil,
    required this.kraft,
    required this.sand,
    required this.rust,
    required this.note,
    required this.chip,
    required this.scrim,
    required this.danger,
  });

  static const light = NgPalette(
    paper: Color(0xFFFAFAF8),
    ink: Color(0xFF1A1A1A),
    pencil: Color(0xFF4A4A4A),
    kraft: Color(0xFFC4A77D),
    sand: Color(0xFFD4C4A8),
    rust: Color(0xFF8B4513),
    note: Color(0xFFFFFEF0),
    chip: Color(0xFFF1EBDF),
    scrim: Color(0x611A1A1A), // .38
    danger: Color(0xFFA0361C),
  );

  /// Pro desk: warm kraft paper under your notes.
  static const kraftDesk = NgPalette(
    paper: Color(0xFFE8DCC6),
    ink: Color(0xFF1A1A1A),
    pencil: Color(0xFF473F33),
    kraft: Color(0xFFA88456),
    sand: Color(0xFFC9B48F),
    rust: Color(0xFF8B4513),
    note: Color(0xFFFFFBEF),
    chip: Color(0xFFDDCDB0),
    scrim: Color(0x611A1A1A),
    danger: Color(0xFFA0361C),
  );

  static const sageDesk = NgPalette(
    paper: Color(0xFFEEF2E8),
    ink: Color(0xFF1A1A1A),
    pencil: Color(0xFF454B40),
    kraft: Color(0xFF9FB08A),
    sand: Color(0xFFCBD6BE),
    rust: Color(0xFF8B4513),
    note: Color(0xFFFBFDF7),
    chip: Color(0xFFE1E9D7),
    scrim: Color(0x611A1A1A),
    danger: Color(0xFFA0361C),
  );

  static const blushDesk = NgPalette(
    paper: Color(0xFFFBF0F0),
    ink: Color(0xFF1A1A1A),
    pencil: Color(0xFF4D4343),
    kraft: Color(0xFFD3A7A7),
    sand: Color(0xFFEBCFCF),
    rust: Color(0xFF8B4513),
    note: Color(0xFFFFFDFB),
    chip: Color(0xFFF4E1E1),
    scrim: Color(0x611A1A1A),
    danger: Color(0xFFA0361C),
  );

  /// Palette for a public-page / app desk name.
  static NgPalette forDesk(String desk) => switch (desk) {
        'kraft' => kraftDesk,
        'sage' => sageDesk,
        'blush' => blushDesk,
        'midnight' => dark,
        _ => light,
      };

  static const dark = NgPalette(
    paper: Color(0xFF1F1C18),
    ink: Color(0xFFF4EFE6),
    pencil: Color(0xFFCFC6B6),
    kraft: Color(0xFFA88D66),
    sand: Color(0xFF4B4339),
    rust: Color(0xFFE8A56E),
    note: Color(0xFF2A2620),
    chip: Color(0xFF2E2923),
    scrim: Color(0x8C000000), // .55
    danger: Color(0xFFF08A6E),
  );
}
