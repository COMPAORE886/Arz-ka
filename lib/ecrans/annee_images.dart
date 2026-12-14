/// « Ton année en images » : quelques pages vraies sur l'année, et le pagne tissé de ses jours, à garder en image
/// sans aucun montant. On avance d'un toucher ; seul, ça avance aussi, sauf si le téléphone demande le calme.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/pagne.dart';
import '../domaine/analyses.dart' show joursDeLaSemaine;
import '../domaine/annee_images.dart';
import '../domaine/annees.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/nom.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';

void ouvrirAnneeEnImages(BuildContext context, int annee) =>
    Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: context.calme ? Duration.zero : const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => EcranAnneeEnImages(annee: annee),
      transitionsBuilder: (_, a, _, enfant) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOutCubic), child: enfant),
    ));

/// La nuit chaude des récits : un indigo brun, du miel, de l'écru.
const _nuit = Color(0xFF211A2C), _ecru = Color(0xFFF6EEDD), _miel = Color(0xFFF2C14E), _doux = Color(0xFFCFC3AE);

class EcranAnneeEnImages extends StatefulWidget {
  const EcranAnneeEnImages({super.key, required this.annee});
  final int annee;

  @override
  State<EcranAnneeEnImages> createState() => _EcranAnneeEnImagesState();
}

class _EcranAnneeEnImagesState extends State<EcranAnneeEnImages> with SingleTickerProviderStateMixin {
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final RecitAnnee _recit = RecitAnnee(_etat.donnees, widget.annee, _etat.maintenant);
  late final List<Widget Function(BuildContext)> _pages = _composer();
  late final AnimationController _temps = AnimationController(vsync: this, duration: const Duration(seconds: 7))..addStatusListener(_fini);
  final _affiche = GlobalKey();
  int _page = 0;

  bool get _seul => !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) && !(MediaQuery.maybeAccessibleNavigationOf(context) ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seul && !_temps.isAnimating && _page < _pages.length - 1) _temps.forward(from: 0);
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  void _fini(AnimationStatus s) {
    if (s == AnimationStatus.completed) _aller(1);
  }

  void _aller(int pas) {
    final n = _page + pas;
    if (n < 0) return;
    if (n >= _pages.length) {
      Navigator.of(context).maybePop();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _page = n);
    // La dernière page, le pagne, attend qu'on l'ait regardé.
    if (_seul && n < _pages.length - 1) {
      _temps.forward(from: 0);
    } else {
      _temps.stop();
    }
  }

  List<Widget Function(BuildContext)> _composer() {
    final r = _recit;
    final premier = premiereDonnee(_etat.donnees);
    return [
      (context) => _Page(
            sur: 'Avec $nomApp',
            grand: 'Ton année ${r.annee}',
            detail: '${r.nombre} ${pluriel(r.nombre, 'dépense notée', 'dépenses notées')}, ${r.joursConnus} ${pluriel(r.joursConnus, 'jour suivi', 'jours suivis')}.',
            visuel: const CalebasseLiquide(niveau: 0.82, taille: 150),
          ),
      if (r.moisVecus > 0)
        (context) => _Page(
              sur: 'Jusqu’à la paie',
              grand: r.moisTenus == r.moisVecus ? '${r.moisVecus} ${pluriel(r.moisVecus, 'mois tenu', 'mois tenus')} sur ${r.moisVecus}' : '${r.moisTenus} mois tenus sur ${r.moisVecus}',
              detail: 'Un mois tenu finit sans que l’argent de tous les jours passe sous zéro.',
              visuel: Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                for (var i = 0; i < r.moisVecus; i++) CalebasseLiquide(niveau: i < r.moisTenus ? 0.7 : 0.08, alerte: i >= r.moisTenus, taille: 44),
              ]),
            ),
      if (r.calebasseDeLAnnee case (final c, final v)?)
        (context) => _Page(
              sur: 'La calebasse de l’année',
              grand: c.nom,
              detail: '${context.f(v)}, soit ${context.f(v ~/ (r.joursConnus < 1 ? 1 : r.joursConnus))} par jour. Loyer et factures mis à part.',
              visuel: Icon(iconeDe(c.icone), size: 96, color: _miel),
            ),
      if (r.motDeLAnnee case (final mot, final fois)?)
        (context) => _Page(sur: 'Le mot de l’année', grand: '«\u00A0$mot\u00A0»', detail: 'Noté $fois fois.', visuel: const Icon(Icons.format_quote_rounded, size: 88, color: _miel)),
      if (r.jours case (cher: final cher, calme: final calme)?)
        (context) => _Page(
              sur: 'Tes jours',
              grand: 'Le ${joursDeLaSemaine[cher]} coûte le plus',
              detail: 'Le ${joursDeLaSemaine[calme]} est le plus calme. Pour les dépenses de tous les jours.',
              visuel: _Semaine(cher: cher, calme: calme),
            ),
      // Aucun jour sans dépense : la page ne dirait rien d'utile.
      if (r.joursSansDepense > 0)
        (context) => _Page(
            sur: 'Des jours tranquilles',
            grand: '${r.joursSansDepense} ${pluriel(r.joursSansDepense, 'jour')} sans dépense',
            detail: 'Sur ${r.joursConnus} jours suivis.',
            visuel: const Icon(Icons.nights_stay_rounded, size: 88, color: _miel),
          ),
      if (r.epargne > 0)
        (context) => _Page(sur: 'Mis de côté', grand: context.f(r.epargne), detail: 'Versés à ton épargne cette année.', visuel: const Icon(Icons.savings_rounded, size: 88, color: _miel)),
      (context) => _Page(
            sur: 'Ton année, tissée',
            grand: 'Le pagne de ${r.annee}',
            detail: 'Une bande par mois, une case par jour. Plus la couleur est profonde, plus la journée a coûté. Indigo\u00A0: rien dépensé.',
            visuel: RepaintBoundary(
              key: _affiche,
              child: Container(
                color: _nuit,
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.42),
                    child: Pagne(annee: r.annee, parJour: r.parJour, connusDepuis: premier ?? DateTime(r.annee), connusJusqua: plusJours(jour(_etat.maintenant), 1)),
                  ),
                  const SizedBox(height: 8),
                  Text('Mon année ${r.annee} · $nomApp', style: manrope(12, graisse: 700, couleur: _doux)),
                ]),
              ),
            ),
            action: ('Garder l’image', _garder),
          ),
    ];
  }

  /// L'image du pagne, sans un seul montant, enregistrée où la personne le choisit.
  Future<void> _garder() async {
    final rendu = _affiche.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (rendu == null) return;
    final fichiers = Services.de(context).fichiers;
    final image = await rendu.toImage(pixelRatio: 3);
    final octets = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (octets == null || !mounted) return;
    final garde = await fichiers.enregistrer('arzeka-annee-${widget.annee}.png', octets.buffer.asUint8List());
    if (garde && mounted) annoncer(context, 'Image enregistrée. Elle ne montre aucun montant.');
  }

  @override
  Widget build(BuildContext context) {
    PorteeEtat.de(context);
    final largeur = MediaQuery.sizeOf(context).width;
    return Theme(
      data: Theme.of(context).copyWith(brightness: Brightness.dark),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _nuit,
          body: SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _aller(d.localPosition.dx < largeur / 3 ? -1 : 1),
              onLongPressStart: (_) => _temps.stop(),
              onLongPressEnd: (_) {
                if (_seul && _page < _pages.length - 1) _temps.forward();
              },
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
                  child: Row(children: [
                    for (var i = 0; i < _pages.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: AnimatedBuilder(
                              animation: _temps,
                              builder: (context, _) => LinearProgressIndicator(
                                value: i < _page ? 1 : (i > _page ? 0 : (_seul && _page < _pages.length - 1 ? _temps.value : 1)),
                                minHeight: 3,
                                backgroundColor: _ecru.withValues(alpha: 0.22),
                                color: _ecru,
                              ),
                            ),
                          ),
                        ),
                      ),
                    IconButton(tooltip: 'Fermer', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded, color: _ecru)),
                  ]),
                ),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: AnimatedSwitcher(
                      duration: context.calme ? Duration.zero : const Duration(milliseconds: 380),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (enfant, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a), child: enfant),
                      ),
                      child: KeyedSubtree(key: ValueKey(_page), child: _pages[_page](context)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(_page < _pages.length - 1 ? 'Touche pour continuer' : 'Touche pour fermer', style: manrope(12, couleur: _doux.withValues(alpha: 0.7))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.sur, required this.grand, required this.detail, required this.visuel, this.action});
  final String sur;
  final String grand;
  final String detail;
  final Widget visuel;
  final (String, Future<void> Function())? action;

  @override
  Widget build(BuildContext context) {
    final calme = context.calme;
    final mots = grand.split(' ');
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight - 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: visuel),
              const SizedBox(height: 28),
              Text(sur.toUpperCase(), style: manrope(12.5, graisse: 800, couleur: _miel, espacement: 1.6)),
              const SizedBox(height: 8),
              // Les mots montent l'un après l'autre.
              Wrap(children: [
                for (final (i, m) in mots.indexed)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: calme ? 1 : 0, end: 1),
                    duration: Duration(milliseconds: calme ? 0 : 520 + i * 90),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, enfant) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: enfant)),
                    child: Text('$m ', style: fraunces(36, graisse: 620, couleur: _ecru)),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(detail, style: manrope(15.5, couleur: _doux, hauteur: 1.45)),
              if (action case (final texte, final faire)?)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _miel, foregroundColor: _nuit),
                    onPressed: () => agir(context, faire),
                    icon: const Icon(Icons.download_rounded),
                    label: Text(texte),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sept jours, le plus cher et le plus calme marqués.
class _Semaine extends StatelessWidget {
  const _Semaine({required this.cher, required this.calme});
  final int cher;
  final int calme;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var j = 1; j <= 7; j++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(children: [
                Container(
                  width: 30,
                  height: j == cher ? 96 : (j == calme ? 22 : 48),
                  decoration: BoxDecoration(color: j == cher ? _miel : (j == calme ? const Color(0xFF2E3A6B) : _ecru.withValues(alpha: 0.25)), borderRadius: BorderRadius.circular(8)),
                ),
                const SizedBox(height: 6),
                Text(joursDeLaSemaine[j].substring(0, 1).toUpperCase(), style: manrope(12, graisse: 700, couleur: _doux)),
              ]),
            ),
        ]),
      );
}
