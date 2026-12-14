part of 'graphiques.dart';

/// L'encre qui se lit sur une case de couleur.
Color encreSur(Color fond) {
  final clair = fond.computeLuminance() > 0.22;
  return clair ? const Color(0xFF2B1A0E) : const Color(0xFFFFFDF8);
}

// ————— L'anneau —————

class PartAnneau {
  const PartAnneau(this.nom, this.valeur, this.couleur);
  final String nom;
  final int valeur;
  final Color couleur;
}

/// Un anneau de parts à toucher. La part choisie s'avance, les autres s'effacent ; le centre dit le reste.
class Anneau extends StatelessWidget {
  const Anneau({super.key, required this.parts, required this.description, this.choisi, this.surChoix, this.taille = 236, this.epaisseur = 30, this.centre});

  final List<PartAnneau> parts;
  final String description;
  final int? choisi;

  /// Reçoit le rang touché, ou null quand on touche le centre.
  final ValueChanged<int?>? surChoix;
  final double taille;
  final double epaisseur;
  final Widget? centre;

  /// Le début et l'ouverture de chaque part. Une part minuscule garde de quoi être vue.
  static List<(double, double)> angles(List<PartAnneau> parts) {
    const minimum = 0.05;
    final total = math.max(1, parts.fold(0, (s, x) => s + x.valeur));
    final bruts = [for (final x in parts) math.max(minimum, x.valeur / total * 2 * math.pi)];
    final somme = bruts.fold(0.0, (s, x) => s + x);
    var a = -math.pi / 2;
    return [
      for (final b in bruts)
        () {
          final ouverture = b / somme * 2 * math.pi;
          final r = (a, ouverture);
          a += ouverture;
          return r;
        }(),
    ];
  }

  void _toucher(Offset o) {
    final v = o - Offset(taille / 2, taille / 2);
    final r = v.distance;
    if (r < taille / 2 - epaisseur - 14) {
      if (choisi != null) surChoix!(null);
      return;
    }
    if (r > taille / 2 + 8) return;
    var a = math.atan2(v.dy, v.dx);
    if (a < -math.pi / 2) a += 2 * math.pi;
    final liste = angles(parts);
    final i = liste.lastIndexWhere((x) => a >= x.$1);
    if (i < 0) return;
    HapticFeedback.selectionClick();
    surChoix!(i);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final duree = context.calme ? Duration.zero : const Duration(milliseconds: 800);
    return Semantics(
      image: true,
      label: description,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: surChoix == null ? null : (d) => _toucher(d.localPosition),
        child: SizedBox.square(
          dimension: taille,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(Object.hashAll([for (final x in parts) (x.nom, x.valeur)])),
            tween: Tween(begin: 0, end: 1),
            duration: duree,
            curve: Curves.easeOutCubic,
            builder: (context, t, enfant) => TweenAnimationBuilder<double>(
              key: ValueKey(choisi),
              tween: Tween(begin: 0, end: 1),
              duration: duree * 0.35,
              curve: Curves.easeOutBack,
              builder: (context, s, _) => CustomPaint(painter: _PeintreAnneau(p, t, parts, choisi, s, epaisseur), child: enfant),
            ),
            child: Center(child: SizedBox(width: (taille - 2 * epaisseur) * 0.74, child: centre)),
          ),
        ),
      ),
    );
  }
}

class _PeintreAnneau extends CustomPainter {
  _PeintreAnneau(this.p, this.t, this.parts, this.choisi, this.elan, this.epaisseur);
  final Palette p;
  final double t;
  final List<PartAnneau> parts;
  final int? choisi;
  final double elan;
  final double epaisseur;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final dehors = size.width / 2 - 7, dedans = dehors - epaisseur;
    if (parts.isEmpty) {
      canvas.drawCircle(
        centre,
        (dehors + dedans) / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = epaisseur
          ..color = p.surfaceRelevee,
      );
      return;
    }
    const coin = 4.0;
    final liste = Anneau.angles(parts);
    for (final (i, (debut, ouverture)) in liste.indexed) {
      final vise = i == choisi;
      final r2 = dehors + (vise ? 6 * elan : 0) - coin, r1 = dedans - (vise ? 2 * elan : 0) + coin;
      // Deux points d'air entre deux parts, sauf quand il n'y en a qu'une.
      final air = parts.length == 1 ? 0.0 : 1.5 + coin;
      final a = -math.pi / 2 + (debut + math.pi / 2) * t, o = ouverture * t;
      final p2 = air / r2, p1 = air / r1;
      if (o <= 2 * p1) continue;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: centre, radius: r2), a + p2, math.min(o - 2 * p2, 6.2831), true)
        ..arcTo(Rect.fromCircle(center: centre, radius: r1), a + o - p1, -math.min(o - 2 * p1, 6.2831), false)
        ..close();
      final couleur = parts[i].couleur.withValues(alpha: choisi == null || vise ? 1 : 0.32);
      canvas.drawPath(path, Paint()..color = couleur);
      if (choisi == null || vise) {
        canvas.drawPath(
          path,
          Paint()
            ..color = couleur
            ..style = PaintingStyle.stroke
            ..strokeWidth = coin * 2
            ..strokeJoin = StrokeJoin.round,
        );
      } else {
        // Une part effacée est transparente : son contour se dessinerait deux fois par-dessus elle.
        canvas.drawPath(Path.combine(PathOperation.difference, _epaissi(centre, r1 - coin, r2 + coin, a, o), path), Paint()..color = couleur);
      }
    }
  }

  static Path _epaissi(Offset centre, double r1, double r2, double a, double o) => Path()
    ..arcTo(Rect.fromCircle(center: centre, radius: r2), a + 1.5 / r2, o - 3 / r2, true)
    ..arcTo(Rect.fromCircle(center: centre, radius: r1), a + o - 1.5 / r1, -(o - 3 / r1), false)
    ..close();

  @override
  bool shouldRepaint(_PeintreAnneau a) => a.t != t || a.elan != elan || a.choisi != choisi || a.p != p || a.parts != parts;
}

// ————— Le ruban du mois —————

/// L'argent des comptes, soir après soir : plein quand c'est vécu, en pointillés quand c'est prévu.
class RubanDuMois extends StatelessWidget {
  const RubanDuMois(this.points, {super.key, required this.periode, this.choisi, this.surChoix});

  /// Des jours qui se suivent.
  final List<PointArgent> points;
  final Periode periode;
  final DateTime? choisi;
  final ValueChanged<DateTime>? surChoix;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final masque = context.masque;
    final rang = choisi == null ? null : points.indexWhere((x) => x.date == choisi);
    final dernierReel = points.lastWhere((x) => !x.prevu, orElse: () => points.first);
    int indice(Offset o, Size s) => ((o.dx - _PeintreRuban.gauche) / ((s.width - _PeintreRuban.gauche - _PeintreRuban.droite) / math.max(1, periode.jours - 1))).round() - ecartJours(periode.debut, points.first.date);
    return _Toile(
      hauteur: 188,
      nombre: points.length,
      choisi: rang,
      surChoix: surChoix == null ? null : (i) => surChoix!(points[i].date),
      description: 'L’argent de tes comptes\u00A0: ${context.dit(dernierReel.valeur)} le ${dateCourte(dernierReel.date)}'
          '${points.last.prevu ? ', ${context.dit(points.last.valeur)} prévus le ${dateCourte(points.last.date)}' : ''}.',
      rang: (o, s) => indice(o, s).clamp(0, points.length - 1),
      peindre: (t, e) => _PeintreRuban(context.palette, t, e, points, periode, rang == -1 ? null : rang, masque),
    );
  }
}

class _PeintreRuban extends _Peintre {
  _PeintreRuban(Palette p, double t, TextScaler e, this.points, this.periode, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll([for (final x in points) (x.valeur, x.date, x.prevu)]), choisi, masque, periode.debut));
  static const gauche = 44.0, droite = 10.0;

  final List<PointArgent> points;
  final Periode periode;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    final valeurs = [for (final x in points) x.valeur];
    final crans = graduations(math.min(0, valeurs.reduce(math.min)), math.max(1, valeurs.reduce(math.max)), nombre: 3);
    final bas = size.height - 22;
    double y(num v) => bas - (bas - 12) * (v - crans.first) / (crans.last - crans.first);
    final depart = ecartJours(periode.debut, points.first.date);
    double x(int i) => gauche + (size.width - gauche - droite) * (i + depart) / math.max(1, periode.jours - 1);
    axe(canvas, size, crans, y, gauche, masque: masque);
    if (crans.first < 0) {
      canvas.drawRect(Rect.fromLTRB(gauche, y(0), size.width, bas), Paint()..color = p.piment.withValues(alpha: 0.09));
      _ecrire(canvas, 'sous zéro', Offset(gauche + 6, y(0) + 10), doux, echelle: echelle);
    }
    final reel = math.max(0, points.lastIndexWhere((q) => !q.prevu));
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, gauche + (size.width - gauche) * t, size.height));
    final ligne = Path()..moveTo(x(0), y(valeurs[0]));
    for (var i = 1; i <= reel; i++) {
      ligne.lineTo(x(i), y(valeurs[i]));
    }
    final aire = Path.from(ligne)
      ..lineTo(x(reel), y(0))
      ..lineTo(x(0), y(0))
      ..close();
    canvas.drawPath(
      aire,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.serieIndigo.withValues(alpha: 0.26), p.serieIndigo.withValues(alpha: 0.02)]).createShader(Rect.fromLTRB(0, 0, 1, bas)),
    );
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = p.serieIndigo;
    canvas.drawPath(ligne, trait);
    if (reel < points.length - 1) {
      final prevue = Path()..moveTo(x(reel), y(valeurs[reel]));
      for (var i = reel + 1; i < points.length; i++) {
        prevue.lineTo(x(i), y(valeurs[i]));
      }
      for (final m in prevue.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), trait);
        }
      }
    }
    canvas.restore();
    if (reel < points.length - 1) {
      canvas.drawLine(Offset(x(reel), 6), Offset(x(reel), bas), Paint()..color = p.texte.withValues(alpha: 0.22));
    }
    final vise = choisi ?? reel;
    if (choisi != null) canvas.drawLine(Offset(x(vise), 4), Offset(x(vise), bas), Paint()..color = p.texte.withValues(alpha: 0.4));
    if (t > 0.95 || choisi != null) {
      canvas.drawCircle(Offset(x(vise), y(valeurs[vise])), 7, Paint()..color = p.surface);
      canvas.drawCircle(Offset(x(vise), y(valeurs[vise])), 4.8, Paint()..color = p.serieIndigo);
    }
    // Le premier jour, le dernier, et une date par quart au milieu.
    final jours = periode.jours;
    for (final i in {0, jours ~/ 3, jours * 2 ~/ 3, jours - 1}) {
      final xx = gauche + (size.width - gauche - droite) * i / math.max(1, jours - 1);
      _ecrire(canvas, jourEtMois(plusJours(periode.debut, i)), Offset(i == jours - 1 ? size.width : xx, size.height - 8), doux,
          ancre: i == 0 ? Alignment.centerLeft : i == jours - 1 ? Alignment.centerRight : Alignment.center, echelle: echelle);
    }
  }
}

// ————— Ce qui s'accumule —————

/// Le total dépensé, jour après jour, comparé à la période d'avant : la pente dit si l'argent part plus vite.
class CourbeCumul extends StatelessWidget {
  const CourbeCumul({super.key, required this.ici, this.avant, required this.periode, this.choisi, this.surChoix});

  final List<int> ici;
  final List<int>? avant;
  final Periode periode;
  final int? choisi;
  final ValueChanged<int>? surChoix;

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    return _Toile(
      hauteur: 188,
      nombre: ici.length,
      choisi: choisi,
      surChoix: surChoix,
      description: 'Dépenses qui s’accumulent\u00A0: ${context.dit(ici.last)} en ${ici.length} ${pluriel(ici.length, 'jour')}'
          '${avant == null ? '' : ', contre ${context.dit(avant![math.min(ici.length, avant!.length) - 1])} au même moment avant'}.',
      rang: (o, s) => ((o.dx - _PeintreCumul.gauche) / ((s.width - _PeintreCumul.gauche - _PeintreCumul.droite) / math.max(1, periode.jours - 1))).round().clamp(0, ici.length - 1),
      peindre: (t, e) => _PeintreCumul(context.palette, t, e, ici, avant, periode, choisi, masque),
    );
  }
}

class _PeintreCumul extends _Peintre {
  _PeintreCumul(Palette p, double t, TextScaler e, this.ici, this.avant, this.periode, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll(ici), avant == null ? null : Object.hashAll(avant), choisi, masque, periode.debut));
  static const gauche = 44.0, droite = 10.0;

  final List<int> ici;
  final List<int>? avant;
  final Periode periode;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    final jours = periode.jours;
    final haut = [...ici, ...?avant, 1].reduce(math.max);
    final crans = graduations(0, haut, nombre: 3);
    final bas = size.height - 22;
    double y(num v) => bas - (bas - 10) * v / crans.last;
    double x(int i) => gauche + (size.width - gauche - droite) * i / math.max(1, jours - 1);
    axe(canvas, size, crans, y, gauche, masque: masque);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, gauche + (size.width - gauche) * t, size.height));
    Path courbe(List<int> v) {
      final c = Path()..moveTo(x(0), y(v[0]));
      for (var i = 1; i < v.length && i < jours; i++) {
        c.lineTo(x(i), y(v[i]));
      }
      return c;
    }

    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (avant != null && avant!.isNotEmpty) {
      for (final m in courbe(avant!).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), trait
            ..strokeWidth = 1.8
            ..color = p.texteDoux);
        }
      }
    }
    final ligne = courbe(ici);
    final fin = math.min(ici.length, jours) - 1;
    final aire = Path.from(ligne)
      ..lineTo(x(fin), y(0))
      ..lineTo(x(0), y(0))
      ..close();
    canvas.drawPath(aire, Paint()..color = p.serieMiel.withValues(alpha: 0.16));
    canvas.drawPath(ligne, trait
      ..strokeWidth = 2.6
      ..color = p.serieMiel);
    canvas.restore();
    final vise = choisi ?? fin;
    if (choisi != null) canvas.drawLine(Offset(x(vise), 4), Offset(x(vise), bas), Paint()..color = p.texte.withValues(alpha: 0.4));
    if (t > 0.95 || choisi != null) {
      canvas.drawCircle(Offset(x(vise), y(ici[vise])), 7, Paint()..color = p.surface);
      canvas.drawCircle(Offset(x(vise), y(ici[vise])), 4.8, Paint()..color = p.serieMiel);
    }
    for (final i in {0, if (jours > 4) jours ~/ 2, jours - 1}) {
      _ecrire(canvas, jourEtMois(plusJours(periode.debut, i)), Offset(i == jours - 1 ? size.width : x(i), size.height - 8), doux,
          ancre: i == 0 ? Alignment.centerLeft : i == jours - 1 ? Alignment.centerRight : Alignment.center, echelle: echelle);
    }
  }
}

// ————— Mois empilés —————

class Couche {
  const Couche(this.nom, this.couleur, this.valeurs);
  final String nom;
  final Color couleur;

  /// Une valeur par mois.
  final List<int> valeurs;
}

/// Un mois par barre, une couleur par calebasse, et la moyenne en travers.
class BarresEmpilees extends StatelessWidget {
  const BarresEmpilees({super.key, required this.mois, required this.couches, this.moyenne, this.choisi, this.surChoix});

  final List<DateTime> mois;
  final List<Couche> couches;
  final int? moyenne;
  final int? choisi;
  final ValueChanged<int>? surChoix;

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    return _Toile(
      hauteur: 208,
      nombre: mois.length,
      choisi: choisi,
      surChoix: surChoix,
      description: 'Dépenses par mois et par calebasse, sur ${mois.length} mois. Les chiffres sont dans le tableau qui suit.',
      rang: (o, s) => ((o.dx - _PeintreEmpile.gauche) / ((s.width - _PeintreEmpile.gauche) / mois.length)).floor(),
      peindre: (t, e) => _PeintreEmpile(context.palette, t, e, mois, couches, moyenne, choisi, masque),
    );
  }
}

class _PeintreEmpile extends _Peintre {
  _PeintreEmpile(Palette p, double t, TextScaler e, this.mois, this.couches, this.moyenne, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll([for (final c in couches) ...c.valeurs]), mois.first, moyenne, choisi, masque));
  static const gauche = 44.0;

  final List<DateTime> mois;
  final List<Couche> couches;
  final int? moyenne;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    int total(int i) => couches.fold(0, (s, c) => s + math.max(0, c.valeurs[i]));
    final crans = graduations(0, [for (var i = 0; i < mois.length; i++) total(i), moyenne ?? 1, 1].reduce(math.max), nombre: 3);
    final bas = size.height - 22;
    double y(num v) => bas - (bas - 10) * v / crans.last;
    axe(canvas, size, crans, y, gauche, masque: masque);
    final pas = (size.width - gauche) / mois.length;
    final largeur = math.max(3.0, math.min(30.0, pas - 8));
    for (var i = 0; i < mois.length; i++) {
      final centre = gauche + pas * (i + 0.5);
      final vif = choisi == null || choisi == i;
      // Les barres se lèvent l'une après l'autre.
      final leve = ((t * 1.5) - 0.5 * i / mois.length).clamp(0.0, 1.0);
      var somme = 0;
      final sommet = total(i);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndCorners(Rect.fromLTRB(centre - largeur / 2, y(sommet * leve), centre + largeur / 2, bas), topLeft: const Radius.circular(6), topRight: const Radius.circular(6)));
      for (final c in couches) {
        final v = math.max(0, c.valeurs[i]);
        if (v == 0) continue;
        final b = y(somme * leve), h = y((somme + v) * leve);
        canvas.drawRect(Rect.fromLTRB(centre - largeur / 2, h + (b - h > 4 && somme + v < sommet ? 1.5 : 0), centre + largeur / 2, b), Paint()..color = c.couleur.withValues(alpha: vif ? 1 : 0.35));
        somme += v;
      }
      canvas.restore();
      final saut = (40 / pas).ceil();
      if ((mois.length - 1 - i) % saut == 0) {
        _ecrire(canvas, moisCourt(mois[i]), Offset(centre, size.height - 8), i == choisi ? doux.copyWith(color: p.texte) : doux, ancre: Alignment.center, echelle: echelle);
      }
    }
    if (moyenne != null && t > 0.6) {
      final yy = y(moyenne!);
      final trait = Paint()
        ..color = p.texte.withValues(alpha: 0.65)
        ..strokeWidth = 1.4;
      for (var xx = gauche; xx < size.width; xx += 8) {
        canvas.drawLine(Offset(xx, yy), Offset(math.min(xx + 4, size.width), yy), trait);
      }
    }
  }
}

// ————— Les jours de la semaine —————

/// Ce que coûte en moyenne chaque jour de la semaine. Le plus cher ressort.
class RythmeSemaine extends StatelessWidget {
  const RythmeSemaine(this.moyennes, {super.key, this.choisi, this.surChoix});

  /// Du lundi au dimanche.
  final List<int> moyennes;
  final int? choisi;
  final ValueChanged<int>? surChoix;

  static const jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    return _Toile(
      hauteur: 138,
      nombre: 7,
      choisi: choisi,
      surChoix: surChoix,
      description: 'Dépense moyenne par jour de la semaine\u00A0: ${[for (final (i, v) in moyennes.indexed) '${jours[i]} ${context.dit(v)}'].join(', ')}.',
      rang: (o, s) => (o.dx / (s.width / 7)).floor(),
      peindre: (t, e) => _PeintreSemaine(context.palette, t, e, moyennes, choisi, masque),
    );
  }
}

class _PeintreSemaine extends _Peintre {
  _PeintreSemaine(Palette p, double t, TextScaler e, this.moyennes, this.choisi, this.masque) : super(p, t, e, (Object.hashAll(moyennes), choisi, masque));
  final List<int> moyennes;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    final maximum = math.max(1, moyennes.reduce(math.max));
    final pas = size.width / 7, bas = size.height - 22;
    for (final (i, v) in moyennes.indexed) {
      final centre = pas * (i + 0.5);
      final leve = ((t * 1.6) - 0.6 * i / 7).clamp(0.0, 1.0);
      final h = math.max(4.0, (bas - 22) * v / maximum * leve);
      final fort = choisi == null ? v == maximum && v > 0 : choisi == i;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(centre - 12, bas - h, centre + 12, bas), const Radius.circular(8)),
        Paint()..color = fort ? p.serieMiel : p.serieMiel.withValues(alpha: p.sombre ? 0.34 : 0.3),
      );
      if (fort && t > 0.9 && !masque) _ecrire(canvas, abrege(v), Offset(centre, bas - h - 9), doux.copyWith(color: p.texte, fontWeight: FontWeight.w700), ancre: Alignment.center, echelle: echelle);
      _ecrire(canvas, const ['L', 'M', 'M', 'J', 'V', 'S', 'D'][i], Offset(centre, size.height - 8), fort ? doux.copyWith(color: p.texte) : doux, ancre: Alignment.center, echelle: echelle);
    }
  }
}

// ————— L'horloge —————

/// Les vingt-quatre heures en cercle : la longueur d'un rayon dit ce qui part à cette heure-là.
class HorlogeDepenses extends StatelessWidget {
  const HorlogeDepenses(this.parHeure, {super.key, this.choisi, this.surChoix, this.taille = 236, this.centre});

  final List<int> parHeure;
  final int? choisi;
  final ValueChanged<int?>? surChoix;
  final double taille;
  final Widget? centre;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final echelle = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final total = math.max(1, parHeure.fold(0, (s, v) => s + v));
    final tri = [for (var h = 0; h < 24; h++) if (parHeure[h] > 0) h]..sort((a, b) => parHeure[b].compareTo(parHeure[a]));
    return Semantics(
      image: true,
      label: 'Les heures où tu dépenses\u00A0: ${[for (final h in tri.take(3)) '$h heures, ${(parHeure[h] * 100 / total).round()} pour cent'].join('\u00A0; ')}.',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: surChoix == null
            ? null
            : (d) {
                final v = d.localPosition - Offset(taille / 2, taille / 2);
                if (v.distance < taille * 0.2) return surChoix!(null);
                final a = (math.atan2(v.dy, v.dx) + math.pi / 2) % (2 * math.pi);
                HapticFeedback.selectionClick();
                surChoix!((a / (2 * math.pi) * 24).floor() % 24);
              },
        child: SizedBox.square(
          dimension: taille,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: context.calme ? Duration.zero : const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, t, enfant) => CustomPaint(painter: _PeintreHorloge(p, t, echelle, parHeure, choisi), child: enfant),
            child: Center(child: SizedBox(width: taille * 0.34, child: centre)),
          ),
        ),
      ),
    );
  }
}

class _PeintreHorloge extends _Peintre {
  _PeintreHorloge(Palette p, double t, TextScaler e, this.parHeure, this.choisi) : super(p, t, e, (Object.hashAll(parHeure), choisi));
  final List<int> parHeure;
  final int? choisi;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final dehors = size.width / 2 - 20, dedans = size.width * 0.2;
    final maximum = math.max(1, parHeure.reduce(math.max));
    const pas = 2 * math.pi / 24;
    // Le cadran : la nuit un peu plus foncée que le jour.
    final cadran = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dehors - dedans;
    final milieu = Rect.fromCircle(center: centre, radius: (dehors + dedans) / 2);
    canvas.drawArc(milieu, 0, math.pi, false, cadran..color = p.surfaceRelevee.withValues(alpha: 0.55));
    canvas.drawArc(milieu, math.pi, math.pi, false, cadran..color = p.surfaceRelevee);
    for (var h = 0; h < 24; h++) {
      if (parHeure[h] <= 0) continue;
      final a = -math.pi / 2 + h * pas;
      final part = parHeure[h] / maximum;
      // La surface grandit avec la somme : une longue barre ne paraît pas plus lourde qu'elle n'est.
      final r = math.sqrt(dedans * dedans + (dehors * dehors - dedans * dedans) * part * t);
      final vif = choisi == null || choisi == h;
      final secteur = Path()
        ..arcTo(Rect.fromCircle(center: centre, radius: r), a + 0.025, pas - 0.05, true)
        ..arcTo(Rect.fromCircle(center: centre, radius: dedans + 1), a + pas - 0.04, -(pas - 0.08), false)
        ..close();
      canvas.drawPath(secteur, Paint()..color = (part > 0.66 ? p.serieBissap : p.serieMiel).withValues(alpha: vif ? 1 : 0.35));
    }
    for (final (h, texte) in const [(0, 'minuit'), (6, '6\u00A0h'), (12, 'midi'), (18, '18\u00A0h')]) {
      final a = -math.pi / 2 + h * pas;
      final o = centre + Offset(math.cos(a), math.sin(a)) * (dehors + 11);
      _ecrire(canvas, texte, o, doux, ancre: Alignment.center, echelle: echelle);
    }
  }
}

// ————— Le chemin de la santé —————

/// La note du conseiller, paie après paie, de 0 à 100.
class LigneSante extends StatelessWidget {
  const LigneSante(this.points, {super.key});
  final List<(DateTime, int)> points;

  @override
  Widget build(BuildContext context) => _Toile(
        hauteur: 132,
        nombre: points.length,
        choisi: null,
        surChoix: null,
        description: 'Ta note, mois de paie après mois de paie\u00A0: ${[for (final (d, n) in points) '$n fin ${moisEtAnnee(d)}'].join(', ')}.',
        rang: (_, _) => 0,
        peindre: (t, e) => _PeintreSante(context.palette, t, e, points),
      );
}

class _PeintreSante extends _Peintre {
  _PeintreSante(Palette p, double t, TextScaler e, this.points) : super(p, t, e, Object.hashAll(points));
  final List<(DateTime, int)> points;

  @override
  void paint(Canvas canvas, Size size) {
    const marge = 18.0;
    final bas = size.height - 22;
    double y(num v) => bas - 6 - (bas - 26) * v / 100;
    double x(int i) => points.length == 1 ? size.width / 2 : marge + (size.width - 2 * marge) * i / (points.length - 1);
    for (final v in const [0, 50, 100]) {
      canvas.drawLine(Offset(0, y(v)), Offset(size.width, y(v)), Paint()..color = p.filet);
    }
    final ligne = Path()..moveTo(x(0), y(points[0].$2));
    for (var i = 1; i < points.length; i++) {
      final milieu = (x(i - 1) + x(i)) / 2;
      ligne.cubicTo(milieu, y(points[i - 1].$2), milieu, y(points[i].$2), x(i), y(points[i].$2));
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height));
    canvas.drawPath(
      ligne,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = p.serieBissap,
    );
    canvas.restore();
    for (final (i, (date, note)) in points.indexed) {
      if (x(i) > size.width * t + 1) continue;
      final o = Offset(x(i), y(note));
      final dernier = i == points.length - 1;
      canvas.drawCircle(o, dernier ? 7.5 : 6, Paint()..color = p.surface);
      canvas.drawCircle(o, dernier ? 5.4 : 4, Paint()..color = p.serieBissap);
      _ecrire(canvas, '$note', o - const Offset(0, 14), doux.copyWith(color: dernier ? p.texte : p.texteDoux, fontWeight: dernier ? FontWeight.w800 : FontWeight.w600), ancre: Alignment.center, echelle: echelle);
      _ecrire(canvas, moisCourt(date), Offset(x(i), size.height - 8), doux, ancre: Alignment.center, echelle: echelle);
    }
  }
}

/// La santé de l'argent en une fleur de bissap : cinq pétales, un par appui, plus ou moins ouverts selon leurs points.
class FleurSante extends StatelessWidget {
  const FleurSante(this.points, {super.key, this.taille = 190, this.centre});

  /// Sur vingt ; null quand l'appui n'est pas encore mesurable.
  final List<int?> points;
  final double taille;
  final Widget? centre;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ExcludeSemantics(
      excluding: centre == null,
      child: SizedBox.square(
        dimension: taille,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: context.calme ? Duration.zero : const Duration(milliseconds: 1100),
          builder: (context, t, enfant) => CustomPaint(painter: _PeintreFleur(p, t, points), child: enfant),
          child: Center(child: centre),
        ),
      ),
    );
  }
}

class _PeintreFleur extends CustomPainter {
  _PeintreFleur(this.p, this.t, this.points);
  final Palette p;
  final double t;
  final List<int?> points;

  @override
  void paint(Canvas canvas, Size size) {
    final cote = size.width;
    final dehors = cote / 2 - 1, dedans = cote * 0.185;

    // Un pétale couché le long de l'axe x : étroit au cœur, large et ondulé au bord.
    Path petale(double bout, double largeur) {
      final l = bout - dedans;
      Offset q(double u, double v) => Offset(dedans + l * u, largeur * v);
      final path = Path()..moveTo(q(0, 0).dx, 0);
      void courbe(Offset a, Offset b, Offset c) => path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
      courbe(q(0.06, -0.62), q(0.34, -1.02), q(0.64, -1));
      courbe(q(0.86, -0.98), q(1.01, -0.72), q(0.99, -0.4));
      courbe(q(0.98, -0.24), q(0.95, -0.12), q(0.945, 0));
      courbe(q(0.95, 0.12), q(0.98, 0.24), q(0.99, 0.4));
      courbe(q(1.01, 0.72), q(0.86, 0.98), q(0.64, 1));
      courbe(q(0.34, 1.02), q(0.06, 0.62), q(0, 0));
      return path..close();
    }

    final large = cote * 0.235;
    final pas = 2 * math.pi / points.length;
    canvas.save();
    canvas.translate(cote / 2, cote / 2);
    canvas.rotate(-math.pi / 2);
    // D'abord la fleur grande ouverte, pour voir ce qui reste à gagner.
    for (var i = 0; i < points.length; i++) {
      canvas.drawPath(petale(dehors, large), Paint()..color = p.surfaceRelevee);
      canvas.rotate(pas);
    }
    for (final (i, n) in points.indexed) {
      canvas.save();
      canvas.rotate(i * pas);
      if (n != null) {
        final pousse = Curves.easeOutBack.transform((t * 1.5 - 0.5 * i / points.length).clamp(0.0, 1.0));
        final part = n / 20;
        final bout = dedans + (dehors - dedans) * (0.2 + 0.8 * part) * pousse;
        final l = large * (0.32 + 0.68 * part) * pousse;
        if (bout - dedans > 1) {
          final bord = Color.lerp(p.serieBissap, p.surface, p.sombre ? 0.06 : 0.28)!;
          final forme = petale(bout, l);
          // Un liseré clair sépare deux pétales qui se touchent.
          canvas.drawPath(
            forme,
            Paint()
              ..color = p.surfaceRelevee
              ..style = PaintingStyle.stroke
              ..strokeWidth = cote * 0.016,
          );
          canvas.drawPath(
            forme,
            Paint()..shader = RadialGradient(colors: [p.serieBissap, bord], stops: const [0.45, 1]).createShader(Rect.fromCircle(center: Offset.zero, radius: dehors)),
          );
          if (cote > 110) {
            final nervure = Paint()
              ..color = p.surface.withValues(alpha: 0.34)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.1
              ..strokeCap = StrokeCap.round;
            for (final v in const [-0.5, 0.0, 0.5]) {
              final long = bout - dedans;
              canvas.drawPath(
                Path()
                  ..moveTo(dedans + long * 0.2, l * v * 0.3)
                  ..quadraticBezierTo(dedans + long * 0.5, l * v * 0.95, dedans + long * (v == 0 ? 0.74 : 0.7), l * v * 1.1),
                nervure,
              );
            }
          }
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PeintreFleur a) => a.t != t || a.p != p || !identical(a.points, points);
}

// ————— Les tableaux colorés —————

/// Chaque calebasse, mois après mois, comparée à elle-même : plus la case est colorée, plus le mois a coûté cher par rapport à l'habitude.
class TableauChaleur extends StatelessWidget {
  const TableauChaleur({super.key, required this.mois, required this.lignes, this.choisie, this.surChoix});

  final List<DateTime> mois;

  /// Le nom, l'icône, et une somme par mois.
  final List<(String, IconData, List<int>)> lignes;
  final int? choisie;
  final ValueChanged<int>? surChoix;

  /// Cinq tons de miel. Celui du milieu est le mois habituel de la ligne ; le dernier mois, souvent en cours, ne compte pas dans l'habitude.
  static List<(int, Color)> _teintes(Palette p, List<int> valeurs) {
    final passes = [for (final v in valeurs.length > 2 ? valeurs.take(valeurs.length - 1) : valeurs) if (v > 0) v];
    final habitude = passes.isEmpty ? 0 : passes.reduce((a, b) => a + b) ~/ passes.length;
    Color teinte(int v) {
      if (v <= 0) return p.surfaceRelevee;
      final ton = habitude == 0 ? 2 : const [60, 90, 111, 141].where((s) => v * 100 >= habitude * s).length;
      return Color.alphaBlend(p.miel.withValues(alpha: const [0.16, 0.32, 0.5, 0.76, 1.0][ton] * (p.sombre ? 0.82 : 1)), p.surface);
    }

    return [for (final v in valeurs) (v, teinte(v))];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final echelle = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    final masque = context.masque;
    Widget rang(String nom, IconData? icone, List<Widget> cases) => Row(children: [
          Expanded(
            flex: 5,
            child: Row(children: [
              if (icone != null) ...[Icon(icone, size: 16, color: p.texteDoux), const SizedBox(width: 6)],
              Expanded(child: Text(nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: manrope(13, graisse: 640, couleur: p.texte), textScaler: echelle)),
            ]),
          ),
          const SizedBox(width: 6),
          Expanded(flex: 11, child: Row(children: [for (final c in cases) Expanded(child: c)])),
        ]);
    return Column(
      children: [
        ExcludeSemantics(
          child: rang('', null, [for (final m in mois) Center(child: Text(moisCourt(m), maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: manrope(11, graisse: 640, couleur: p.texteDoux), textScaler: echelle))]),
        ),
        const SizedBox(height: 4),
        for (final (i, (nom, icone, valeurs)) in lignes.indexed)
          Semantics(
            button: surChoix != null,
            selected: choisie == i,
            label: '$nom\u00A0: ${[for (final (j, v) in valeurs.indexed) '${moisCourt(mois[j])} ${context.dit(v)}'].join(', ')}',
            excludeSemantics: true,
            onTap: surChoix == null ? null : () => surChoix!(i),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: surChoix == null ? null : () => surChoix!(i),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: choisie == i ? p.texte.withValues(alpha: 0.07) : null),
                child: rang(nom, icone, [
                  for (final (v, couleur) in _teintes(p, valeurs))
                      Container(
                        height: 36,
                        margin: const EdgeInsets.all(1.5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: couleur, borderRadius: BorderRadius.circular(8)),
                        child: v <= 0 || masque
                            ? null
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: FittedBox(fit: BoxFit.scaleDown, child: Text(abrege(v), style: manrope(11, graisse: 700, couleur: encreSur(couleur)), textScaler: echelle)),
                              ),
                      ),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}

/// Ce que chaque calebasse avait reçu et ce qui en est sorti, paie après paie. Le trait est la limite prévue.
class TableauBudgets extends StatelessWidget {
  const TableauBudgets({super.key, required this.mois, required this.lignes, this.surAppui});

  final List<DateTime> mois;
  final List<(String, IconData, List<({int prevu, int depense})>)> lignes;
  final ValueChanged<int>? surAppui;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        for (final (i, (nom, icone, vus)) in lignes.indexed)
          Builder(builder: (context) {
            final tenus = vus.where(aSuffi).length;
            return Semantics(
              button: surAppui != null,
              label: '$nom\u00A0: tenue $tenus fois sur ${vus.length}. ${[for (final (j, v) in vus.indexed) 'paie de ${moisEtAnnee(mois[j])}, ${context.dit(v.depense)} sur ${context.dit(v.prevu)}'].join('\u00A0; ')}',
              excludeSemantics: true,
              onTap: surAppui == null ? null : () => surAppui!(i),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: surAppui == null ? null : () => surAppui!(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(children: [
                    Icon(icone, size: 19, color: p.texteDoux),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: manrope(14.5, graisse: 660, couleur: p.texte)),
                          Text('Tenue $tenus fois sur ${vus.length}', style: manrope(12.5, couleur: p.texteDoux)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(width: vus.length * 18, height: 46, child: CustomPaint(painter: _PeintreBudgets(p, vus))),
                  ]),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _PeintreBudgets extends CustomPainter {
  _PeintreBudgets(this.p, this.vus);
  final Palette p;
  final List<({int prevu, int depense})> vus;

  @override
  void paint(Canvas canvas, Size size) {
    // La limite prévue est à la même hauteur pour toutes : ce qui la dépasse se voit d'un coup d'œil.
    final limite = size.height * 0.3;
    for (final (i, v) in vus.indexed) {
      final x = 18.0 * i + 9;
      RRect barre(double haut, double bas) => RRect.fromRectAndRadius(Rect.fromLTRB(x - 5, haut, x + 5, bas), const Radius.circular(4));
      canvas.drawRRect(barre(limite, size.height), Paint()..color = p.surfaceRelevee);
      if (v.depense <= 0) continue;
      final part = v.prevu <= 0 ? 2.0 : v.depense / v.prevu, trop = !aSuffi(v);
      final dessous = math.min(1.0, part);
      canvas.drawRRect(barre(size.height - (size.height - limite) * dessous, size.height), Paint()..color = trop ? p.piment : p.serieMiel);
      if (trop) canvas.drawRRect(barre(limite - math.max(4, limite * math.min(1.0, part - 1)), limite + 4), Paint()..color = p.piment);
    }
    canvas.drawLine(Offset(0, limite), Offset(size.width, limite), Paint()
      ..color = p.texte.withValues(alpha: 0.7)
      ..strokeWidth = 1.4);
  }

  @override
  bool shouldRepaint(_PeintreBudgets a) => a.p != p || a.vus != vus;
}

// ————— Deux chemins d'argent —————

/// L'argent jour par jour, tel qu'il a été (gris) et tel qu'il aurait été ou serait (bissap). La seconde ligne se
/// trace de gauche à droite, comme une plume : la technique du « line drawing » de Jake Archibald (2013),
/// refaite avec les mesures du chemin. En pointillés quand c'est une estimation.
class DeuxCourbes extends StatelessWidget {
  const DeuxCourbes({super.key, required this.jours, this.reel, required this.autre, this.estimee = false, this.choisi, this.surChoix, this.hauteur = 196, required this.description});

  final List<DateTime> jours;
  final List<int>? reel;
  final List<int> autre;
  final bool estimee;
  final int? choisi;
  final ValueChanged<int>? surChoix;
  final double hauteur;
  final String description;

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    return _Toile(
      hauteur: hauteur,
      nombre: jours.length,
      choisi: choisi,
      surChoix: surChoix,
      description: description,
      rang: (o, s) => jours.length < 2 ? 0 : ((o.dx - _PeintreDeuxCourbes.gauche) / ((s.width - _PeintreDeuxCourbes.gauche - 8) / (jours.length - 1))).round().clamp(0, jours.length - 1),
      peindre: (t, e) => _PeintreDeuxCourbes(context.palette, t, e, jours, reel, autre, estimee, choisi, masque),
    );
  }
}

class _PeintreDeuxCourbes extends _Peintre {
  _PeintreDeuxCourbes(Palette p, double t, TextScaler e, this.jours, this.reel, this.autre, this.estimee, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll(autre), Object.hashAll(reel ?? const []), choisi, masque, estimee));
  static const gauche = 44.0;

  final List<DateTime> jours;
  final List<int>? reel;
  final List<int> autre;
  final bool estimee;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    if (jours.isEmpty) return;
    final toutes = [...autre, ...?reel];
    final mini = math.min(0, toutes.reduce(math.min)), maxi = math.max(1, toutes.reduce(math.max));
    final crans = graduations(mini, maxi, nombre: 3);
    final bas = size.height - 22;
    double y(num v) => bas - (bas - 10) * (v - crans.first) / (crans.last - crans.first);
    double x(int i) => jours.length == 1 ? (gauche + size.width) / 2 : gauche + (size.width - gauche - 8) * i / (jours.length - 1);
    axe(canvas, size, crans, y, gauche, masque: masque);
    if (mini < 0) {
      canvas.drawRect(Rect.fromLTRB(gauche, y(0), size.width, bas), Paint()..color = p.piment.withValues(alpha: 0.09));
      _ecrire(canvas, 'sous zéro', Offset(gauche + 6, y(0) + 10), doux, echelle: echelle);
    }
    Path chemin(List<int> v) {
      final c = Path()..moveTo(x(0), y(v[0]));
      for (var i = 1; i < v.length; i++) {
        c.lineTo(x(i), y(v[i]));
      }
      return c;
    }

    Paint trait(Color couleur, double epaisseur) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = epaisseur
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = couleur;
    if (reel case final r?) canvas.drawPath(chemin(r), trait(p.texteDoux.withValues(alpha: 0.7), 2));
    // La ligne se trace au fil de l'avancement.
    final plume = trait(p.bissap, 2.4);
    for (final m in chemin(autre).computeMetrics()) {
      final fin = m.length * t;
      if (!estimee) {
        canvas.drawPath(m.extractPath(0, fin), plume);
      } else {
        for (var d = 0.0; d < fin; d += 9) {
          canvas.drawPath(m.extractPath(d, math.min(d + 5, fin)), plume);
        }
      }
      if (t < 1 && fin > 0) {
        final bout = m.getTangentForOffset(fin)?.position;
        if (bout != null) canvas.drawCircle(bout, 4, Paint()..color = p.bissap);
      }
    }
    if (choisi case final i? when i < jours.length) {
      canvas.drawLine(Offset(x(i), 4), Offset(x(i), bas), Paint()..color = p.texte.withValues(alpha: 0.35));
      for (final (v, c) in [if (reel != null) (reel![i], p.texteDoux), (autre[i], p.bissap)]) {
        canvas.drawCircle(Offset(x(i), y(v)), 6, Paint()..color = p.surface);
        canvas.drawCircle(Offset(x(i), y(v)), 4, Paint()..color = c);
      }
    }
    final saut = math.max(1, (jours.length * 34 / (size.width - gauche)).ceil());
    for (var i = 0; i < jours.length; i += saut) {
      _ecrire(canvas, '${jours[i].day}', Offset(x(i), size.height - 8), doux, ancre: Alignment.center, echelle: echelle);
    }
  }
}
