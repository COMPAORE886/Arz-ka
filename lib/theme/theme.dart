/// « La calebasse et le cauri » : couleurs, typographie et thèmes clair et sombre (voir DESIGN.md).
library;

import 'package:material_ui/material_ui.dart';

/// Les couleurs d'Arzèka, déclinées en clair et en sombre.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.fond,
    required this.surface,
    required this.surfaceRelevee,
    required this.texte,
    required this.texteDoux,
    required this.filet,
    required this.miel,
    required this.mielProfond,
    required this.bissap,
    required this.bissapPlein,
    required this.surBissap,
    required this.piment,
    required this.nere,
    required this.pyrogravure,
    required this.bande,
    required this.sombre,
  });

  final Color fond;
  final Color surface;
  final Color surfaceRelevee;
  final Color texte;
  final Color texteDoux;
  final Color filet;
  final Color miel;
  final Color mielProfond;
  /// Le bissap des mots, des icônes et des traits.
  final Color bissap;

  /// Celui des boutons et des pastilles : il reste profond la nuit, alors que les mots doivent s'éclaircir.
  final Color bissapPlein;
  final Color surBissap;
  final Color piment;
  final Color nere;

  /// Le brun des traits brûlés sur les calebasses.
  final Color pyrogravure;

  /// La bande teinte qui ouvre chaque onglet : un bissap profond, comme un pagne trempé dans l'hibiscus.
  final Color bande;
  final bool sombre;

  /// Les couleurs de ce qui se pose sur la bande : écru, miel, bissap clair.
  Palette get pourBande => Palette(
        fond: bande,
        surface: Color.lerp(bande, const Color(0xFFF6EEDD), 0.08)!,
        surfaceRelevee: Color.lerp(bande, const Color(0xFFF6EEDD), 0.14)!,
        texte: const Color(0xFFFBF3E6),
        texteDoux: const Color(0xFFE3CFC2),
        filet: const Color(0xFFF6EEDD).withValues(alpha: 0.22),
        miel: const Color(0xFFF2C14E),
        mielProfond: const Color(0xFFE0A93A),
        bissap: const Color(0xFFF7A8C4),
        bissapPlein: bissapPlein,
        surBissap: surBissap,
        piment: const Color(0xFFFF9A84),
        nere: const Color(0xFFD7E3A6),
        pyrogravure: const Color(0xFFE9D3B2),
        bande: bande,
        sombre: true,
      );

  static const clair = Palette(
    fond: Color(0xFFF7F2E8),
    surface: Color(0xFFFFFDF8),
    surfaceRelevee: Color(0xFFF0E8DA),
    texte: Color(0xFF2B1A0E),
    texteDoux: Color(0xFF6B5644),
    filet: Color(0xFFE6DCCB),
    miel: Color(0xFFD9A13B),
    mielProfond: Color(0xFFB07A1C),
    bissap: Color(0xFF8E1F48),
    bissapPlein: Color(0xFF8E1F48),
    surBissap: Color(0xFFFFF4F7),
    piment: Color(0xFFB83823),
    nere: Color(0xFF546E1D),
    pyrogravure: Color(0xFF6E4421),
    bande: Color(0xFF3A1128),
    sombre: false,
  );

  static const nuit = Palette(
    fond: Color(0xFF15110D),
    surface: Color(0xFF1F1A15),
    surfaceRelevee: Color(0xFF2A231C),
    texte: Color(0xFFF3EBDD),
    texteDoux: Color(0xFFBDAE9B),
    filet: Color(0xFF3A3129),
    miel: Color(0xFFE4B356),
    mielProfond: Color(0xFFC79236),
    bissap: Color(0xFFDC6A92),
    bissapPlein: Color(0xFFB83F6C),
    surBissap: Color(0xFFFFF4F7),
    piment: Color(0xFFF0745E),
    nere: Color(0xFFA3C25A),
    pyrogravure: Color(0xFFE2C79E),
    bande: Color(0xFF2E1322),
    sombre: true,
  );

  /// Pour les écrans OLED : le fond s'éteint, les surfaces gardent la chaleur de la nuit.
  static const noir = Palette(
    fond: Color(0xFF000000),
    surface: Color(0xFF14110D),
    surfaceRelevee: Color(0xFF221C16),
    texte: Color(0xFFF3EBDD),
    texteDoux: Color(0xFFBDAE9B),
    filet: Color(0xFF332B24),
    miel: Color(0xFFE4B356),
    mielProfond: Color(0xFFC79236),
    bissap: Color(0xFFDC6A92),
    bissapPlein: Color(0xFFB83F6C),
    surBissap: Color(0xFFFFF4F7),
    piment: Color(0xFFF0745E),
    nere: Color(0xFFA3C25A),
    pyrogravure: Color(0xFFE2C79E),
    bande: Color(0xFF220C18),
    sombre: true,
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    return Palette(
      fond: Color.lerp(fond, other.fond, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRelevee: Color.lerp(surfaceRelevee, other.surfaceRelevee, t)!,
      texte: Color.lerp(texte, other.texte, t)!,
      texteDoux: Color.lerp(texteDoux, other.texteDoux, t)!,
      filet: Color.lerp(filet, other.filet, t)!,
      miel: Color.lerp(miel, other.miel, t)!,
      mielProfond: Color.lerp(mielProfond, other.mielProfond, t)!,
      bissap: Color.lerp(bissap, other.bissap, t)!,
      bissapPlein: Color.lerp(bissapPlein, other.bissapPlein, t)!,
      surBissap: Color.lerp(surBissap, other.surBissap, t)!,
      piment: Color.lerp(piment, other.piment, t)!,
      nere: Color.lerp(nere, other.nere, t)!,
      pyrogravure: Color.lerp(pyrogravure, other.pyrogravure, t)!,
      bande: Color.lerp(bande, other.bande, t)!,
      sombre: t < 0.5 ? sombre : other.sombre,
    );
  }
}

/// Les couleurs des graphiques. L'ordre compte : deux voisines se distinguent aussi pour un daltonien
/// (mesuré, voir docs/VALIDATION.md). L'indigo est celui des teinturiers.
extension CouleursDesGraphiques on Palette {
  Color get serieMiel => sombre ? const Color(0xFFB98428) : const Color(0xFFB07A1C);
  Color get serieIndigo => sombre ? const Color(0xFF5B8DD6) : const Color(0xFF2C5AA0);
  Color get serieNere => sombre ? const Color(0xFF7F9C3A) : const Color(0xFF5E7A22);
  Color get serieBissap => sombre ? const Color(0xFFD65B86) : const Color(0xFF8E1F48);
  Color get serieMauve => sombre ? const Color(0xFF8C7BE0) : const Color(0xFF7A5BC7);

  /// Du moins au plus, en une seule teinte.
  List<Color> get rampe => sombre
      ? const [Color(0xFF6B5026), Color(0xFF94702C), Color(0xFFC79236), Color(0xFFF0CE8A)]
      : const [Color(0xFFD3A95A), Color(0xFFB07A1C), Color(0xFF835418), Color(0xFF4A2C12)];
}

extension PaletteDuContexte on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>()!;
  bool get calme => MediaQuery.disableAnimationsOf(this);

  /// Le texte est réglé si grand qu'un montant ne tient plus à côté de son nom : il passe dessous.
  bool get grandTexte => MediaQuery.textScalerOf(this).scale(10) > 15;
}

/// Manrope, la police de l'interface, à la graisse voulue (police variable).
TextStyle manrope(double taille, {double graisse = 500, Color? couleur, double? hauteur, double espacement = 0}) => TextStyle(
      fontFamily: 'Manrope',
      fontSize: taille,
      fontWeight: FontWeight.values[((graisse / 100).round() - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', graisse)],
      color: couleur,
      height: hauteur,
      letterSpacing: espacement,
    );

/// Fraunces, la police des montants : chaude, douce, en chiffres de même largeur.
TextStyle fraunces(double taille, {double graisse = 600, Color? couleur, double douceur = 100, double? hauteur}) => TextStyle(
      fontFamily: 'Fraunces',
      fontSize: taille,
      fontWeight: FontWeight.values[((graisse / 100).round() - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', graisse), FontVariation('SOFT', douceur), FontVariation('opsz', taille.clamp(9, 144))],
      fontFeatures: const [FontFeature.tabularFigures()],
      color: couleur,
      height: hauteur ?? 1.0,
      letterSpacing: taille > 40 ? -taille * 0.02 : 0,
    );

ThemeData construireTheme(Palette p) {
  final schema = ColorScheme(
    brightness: p.sombre ? Brightness.dark : Brightness.light,
    primary: p.bissap,
    onPrimary: p.sombre ? const Color(0xFF2A0A17) : Colors.white,
    secondary: p.miel,
    onSecondary: const Color(0xFF2B1A0E),
    error: p.piment,
    onError: p.sombre ? const Color(0xFF2A0A07) : Colors.white,
    surface: p.surface,
    onSurface: p.texte,
  );
  final texte = TextTheme(
    displayLarge: fraunces(56, couleur: p.texte),
    displayMedium: fraunces(40, couleur: p.texte),
    headlineMedium: manrope(24, graisse: 750, couleur: p.texte, espacement: -0.3),
    titleLarge: manrope(20, graisse: 700, couleur: p.texte),
    titleMedium: manrope(16, graisse: 650, couleur: p.texte),
    bodyLarge: manrope(16, couleur: p.texte, hauteur: 1.45),
    bodyMedium: manrope(14.5, couleur: p.texte, hauteur: 1.45),
    bodySmall: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4),
    labelLarge: manrope(15, graisse: 700, couleur: p.texte),
    labelMedium: manrope(13, graisse: 600, couleur: p.texteDoux),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: p.fond,
    textTheme: texte,
    fontFamily: 'Manrope',
    extensions: [p],
    splashFactory: InkSparkle.splashFactory,
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.bissapPlein,
      side: BorderSide(color: p.pyrogravure.withValues(alpha: p.sombre ? 0.4 : 0.28)),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: manrope(14, graisse: 650, couleur: p.texte),
      secondaryLabelStyle: manrope(14, graisse: 650, couleur: p.surBissap),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: p.texte,
        selectedForegroundColor: p.surBissap,
        selectedBackgroundColor: p.bissapPlein,
        side: BorderSide(color: p.filet),
        textStyle: manrope(13.5, graisse: 680),
        visualDensity: VisualDensity.compact,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: manrope(19, graisse: 760, couleur: p.texte),
      contentTextStyle: manrope(15, couleur: p.texteDoux, hauteur: 1.45),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.fond,
      foregroundColor: p.texte,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: fraunces(22, graisse: 600, couleur: p.texte),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((e) => e.contains(WidgetState.selected) ? p.bissapPlein : p.surfaceRelevee),
      thumbColor: WidgetStateProperty.resolveWith((e) => e.contains(WidgetState.selected) ? p.surBissap : p.texteDoux),
      trackOutlineColor: WidgetStateProperty.resolveWith((e) => e.contains(WidgetState.selected) ? Colors.transparent : p.texteDoux),
    ),
    dividerTheme: DividerThemeData(color: p.filet, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.texte,
      contentTextStyle: manrope(14.5, graisse: 600, couleur: p.fond),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      actionTextColor: p.sombre ? Palette.clair.bissap : p.miel, // Le bandeau prend la couleur du texte : clair la nuit.
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.bissapPlein,
        foregroundColor: p.surBissap,
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
        textStyle: manrope(16, graisse: 750),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.texte,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: p.pyrogravure.withValues(alpha: p.sombre ? 0.5 : 0.35), width: 1.4),
        shape: const StadiumBorder(),
        textStyle: manrope(15, graisse: 700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.bissap, textStyle: manrope(15, graisse: 700)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceRelevee,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.bissap, width: 2)),
      hintStyle: manrope(15, couleur: p.texteDoux),
      labelStyle: manrope(15, couleur: p.texteDoux),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      showDragHandle: true,
      dragHandleColor: p.filet,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
  );
}
