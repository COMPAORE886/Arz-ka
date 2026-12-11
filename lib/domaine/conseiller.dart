/// Le conseiller : cinq appuis mesurés, puis des conseils rangés par urgence. Chacun dit pourquoi, d'après quoi, et quoi faire.
/// Ce sont des règles écrites et relisibles, calculées sur le téléphone : ni intelligence artificielle, ni conseil de placement.
/// Les seuils sont des repères de prudence choisis pour Arzèka (docs/FINANCIAL_RULES.md), pas des règles officielles.
library;

import 'dart:math' as math;

import 'analyses.dart';
import 'calculs.dart';
import 'calendrier.dart';
import 'depenses.dart';
import 'engagements.dart';
import 'format.dart';
import 'modeles.dart';
import 'nom.dart';
import 'questions.dart';
import 'regles.dart';

/// Écrit un montant : en clair, ou masqué en mode discret.
typedef Ecrire = String Function(int montant);

// ————— Les cinq appuis —————

enum Question {
  vivre('Vivre avec ce que tu gagnes'),
  matelas('Avoir un matelas'),
  dettes('Des dettes légères'),
  tenir('Des calebasses qui tiennent'),
  voirVenir('Voir venir');

  const Question(this.libelle);
  final String libelle;
}

class Appui {
  const Appui(this.question, this.points, this.phrase, this.regle);
  final Question question;

  /// Sur vingt ; null tant qu'Arzèka n'a pas de quoi juger.
  final int? points;
  final String phrase;

  /// Comment les points se comptent.
  final String regle;
}

class Sante {
  const Sante(this.appuis);
  final List<Appui> appuis;

  List<int> get _connus => [for (final a in appuis) ?a.points];

  /// Sur cent, d'après les seuls appuis mesurés ; null s'il en manque trop.
  int? get total => _connus.length < 3 ? null : (_connus.fold(0, (s, p) => s + p) * 5 / _connus.length).round();

  String get mot => switch (total) {
        null => 'Encore un peu de patience',
        >= 80 => 'Solide',
        >= 60 => 'Sur la bonne voie',
        >= 40 => 'À consolider',
        _ => 'À reprendre pas à pas',
      };

  factory Sante.de(Donnees d, DateTime maintenant, {Ecrire f = fcfa}) => Sante([
        _vivre(d, maintenant),
        _matelas(d, maintenant, f),
        _dettes(d, maintenant, f),
        _tenir(d, maintenant),
        _voirVenir(d, maintenant),
      ]);

  static int _points(num v) => v.round().clamp(0, 20);

  static Appui _vivre(Donnees d, DateTime maintenant) {
    const regle = 'Trois derniers mois civils complets. 20$fine% de tes revenus gardés donnent 20 points, rien de gardé en donne 8, 20$fine% dépensés en trop n’en donnent aucun.';
    final mois = moisComplets(d, maintenant, 3);
    final revenus = mois.fold(0, (s, m) => s + m.revenus), depenses = mois.fold(0, (s, m) => s + m.depenses);
    if (revenus <= 0) return const Appui(Question.vivre, null, 'Il faut un premier mois civil complet, avec un revenu.', regle);
    final taux = (revenus - depenses) * 100 / revenus;
    final quand = mois.length == 1 ? 'ton dernier mois complet' : 'tes ${mois.length} derniers mois complets';
    return Appui(
      Question.vivre,
      _points(8 + taux * (taux >= 0 ? 0.6 : 0.4)),
      taux >= 0 ? 'Tu gardes ${taux.round()}$fine% de tes revenus sur $quand.' : 'Tu dépenses ${(-taux).round()}$fine% de plus que tes revenus sur $quand.',
      regle,
    );
  }

  static Appui _matelas(Donnees d, DateTime maintenant, Ecrire f) {
    const regle = 'Épargne ou argent réservé (le plus grand des deux), divisé par ta dépense mensuelle moyenne. Trois mois d’avance donnent 20 points\u00A0: un repère courant, pas une règle officielle.';
    final parMois = depenseMensuelle(d, maintenant);
    if (parMois == null) return const Appui(Question.matelas, null, 'Il faut un mois de dépenses complet pour comparer.', regle);
    final cote = argentDeCote(d);
    final dixiemes = cote * 10 ~/ parMois;
    return Appui(
      Question.matelas,
      _points(dixiemes * 2 / 3),
      cote <= 0 ? 'Rien de côté pour l’instant. Un mois de tes dépenses, c’est ${f(parMois)}.' : '${f(cote)} de côté\u00A0: ${enDixiemes(dixiemes)} mois de tes dépenses.',
      regle,
    );
  }

  static Appui _dettes(Donnees d, DateTime maintenant, Ecrire f) {
    const regle = 'Mensualités de tes dettes, divisées par tes revenus mensuels. Aucune dette donne 20 points, 20$fine% des revenus en donnent 10, 40$fine% n’en donnent aucun.';
    final dettes = ordreDesDettes(d);
    if (dettes.isEmpty) return const Appui(Question.dettes, 20, 'Tu ne dois rien à personne.', regle);
    final revenu = revenuMensuel(d, maintenant);
    if (revenu <= 0) return const Appui(Question.dettes, null, 'Il faut connaître tes revenus pour comparer.', regle);
    final charge = _charge(dettes);
    final part = charge * 100 / revenu;
    final sans = dettes.where((x) => x.dette.mensualite == null).length;
    return Appui(
      Question.dettes,
      _points(math.min(19, 20 - part / 2)), // Vingt reste à celui qui ne doit plus rien.
      charge == 0
          ? 'Tu dois ${f(dettes.fold(0, (s, x) => s + x.reste))}, sans mensualité fixée.'
          : 'Tes remboursements prennent ${part.round()}$fine% de tes revenus.${sans == 0 ? '' : ' $sans ${pluriel(sans, 'dette')} sans mensualité, pas ${pluriel(sans, 'comptée')} ici.'}',
      regle,
    );
  }

  static Appui _tenir(Donnees d, DateTime maintenant) {
    const regle = 'Trois derniers mois de paie terminés\u00A0: la part des calebasses du quotidien, des charges et des engagements qui ont suffi, à 2$fine% près.';
    final livre = Livre.de(d);
    final vecus = cyclesVecus(d, maintenant, nombre: 3);
    var suivies = 0, tenues = 0;
    for (final c in vecus) {
      c.calebasses.forEach((id, v) {
        final g = livre.calebasses[id]?.genre;
        if (v.prevu <= 0 || g == Genre.epargne || g == Genre.imprevu) return;
        suivies++;
        if (aSuffi(v)) tenues++;
      });
    }
    if (suivies == 0) return const Appui(Question.tenir, null, 'Il faut un premier mois de paie terminé.', regle);
    return Appui(
      Question.tenir,
      _points(tenues * 20 / suivies),
      tenues == suivies ? 'Aucune calebasse dépassée sur ${vecus.length == 1 ? 'ton dernier mois de paie' : 'tes ${vecus.length} derniers mois de paie'}.' : '$tenues fois sur $suivies, la calebasse a suffi, sur ${vecus.length == 1 ? 'ta dernière paie' : 'tes ${vecus.length} dernières paies'}.',
      regle,
    );
  }

  static Appui _voirVenir(Donnees d, DateTime maintenant) {
    const regle = 'Rien en retard (8 points), tout l’argent réparti (4), de l’argent mis de côté depuis deux mois (4), un quotidien qui tient jusqu’à la paie (4).';
    final livre = Livre.de(d);
    final bilan = calculerBilan(d, maintenant)!;
    final nourri = d.allocations.any((a) => a.montant > 0 && ecartJours(a.date, maintenant) <= 60) ||
        livre.entre(plusJours(maintenant, -60), DateTime(9999)).any((o) => versEpargne(o, livre.estEpargne) > 0);
    final pistes = [
      (8, !attendus(d, maintenant, bilan.aujourdhui).any((a) => a.enRetard(maintenant)), 'régler ce qui est en retard'),
      (4, bilan.nonReparti <= 0, 'ranger l’argent qui attend'),
      (4, nourri, 'mettre un peu de côté'),
      (4, bilan.jourDeManque == null, 'ralentir un peu le quotidien'),
    ];
    final manquent = [for (final (_, fait, quoi) in pistes) if (!fait) quoi];
    return Appui(
      Question.voirVenir,
      pistes.fold<int>(0, (s, x) => s + (x.$2 ? x.$1 : 0)),
      manquent.isEmpty ? 'Rien en retard, tout l’argent est rangé, et tu prépares la suite.' : 'Pour progresser\u00A0: ${manquent.join(', ')}.',
      regle,
    );
  }
}

/// « 2,4 » pour 24 dixièmes.
String enDixiemes(int dixiemes) => '${dixiemes ~/ 10}${dixiemes % 10 == 0 ? '' : ',${dixiemes % 10}'}';

/// L'épargne et l'argent réservé aux objectifs peuvent être les mêmes francs : on ne les additionne pas.
int argentDeCote(Donnees d) => math.max(Livre.de(d).epargne, Livre.de(d).alloue);

/// La dépense d'un mois, en moyenne sur les six derniers mois complets ; null sans mois complet.
int? depenseMensuelle(Donnees d, DateTime maintenant) {
  final mois = moisComplets(d, maintenant, 6);
  final total = mois.fold(0, (s, m) => s + m.depenses);
  return total <= 0 ? null : total ~/ mois.length;
}

/// Le revenu d'un mois, en moyenne sur les six derniers mois complets ; à défaut, le salaire habituel.
int revenuMensuel(Donnees d, DateTime maintenant) {
  final mois = moisComplets(d, maintenant, 6);
  final total = mois.fold(0, (s, m) => s + m.revenus);
  return total <= 0 ? d.reglages!.salaireHabituel : total ~/ mois.length;
}

int _charge(List<SuiviDette> dettes) => dettes.fold(0, (s, x) => s + (x.dette.mensualite ?? 0));

/// La même note, la veille de chacune des dernières paies : le calcul est refait avec ce qu'Arzèka savait alors.
List<(DateTime, int)> chemin(Donnees d, DateTime maintenant, {int nombre = 6}) {
  final points = <(DateTime, int)>[];
  for (final c in cyclesVecus(d, maintenant, nombre: nombre)) {
    bool avant(DateTime x) => x.isBefore(c.fin);
    final veille = plusJours(c.fin, -1);
    final total = Sante.de(
      d.copyWith(
        operations: [for (final o in d.operations) if (avant(o.date)) o],
        allocations: [for (final a in d.allocations) if (avant(a.date)) a],
        cycles: [for (final x in d.cycles) if (avant(x.debut)) x],
        dettes: [for (final x in d.dettes) if (avant(x.debut)) x],
        notes: const [],
      ),
      veille,
    ).total;
    if (total != null) points.add((veille, total));
  }
  return points;
}

// ————— Les conseils —————

/// Ce qu'un bouton de conseil sait ouvrir.
enum Geste {
  voirCalebasses,
  ajusterCalebasse,
  voirAVenir,
  voirCalendrier,
  creerEcheance,
  creerObjectif,
  voirObjectifs,
  voirDettes,
  voirTontines,
  voirDepenses,
  voirFiche,
  sauvegarder,
}

class Conseil {
  const Conseil({
    required this.cle,
    required this.ton,
    required this.titre,
    required this.pourquoi,
    required this.base,
    this.bouton,
    this.geste,
    this.id,
    this.libelle,
    this.montant,
    this.date,
    this.rythme,
  });

  /// Le même conseil garde la même clé : mis de côté, il ne revient pas le lendemain.
  final String cle;
  final Ton ton;
  final String titre;
  final String pourquoi;

  /// Les chiffres qui l'ont fait naître.
  final String base;
  final String? bouton;
  final Geste? geste;

  /// De quoi préparer l'écran suivant. [id] : la calebasse, la fiche, selon le geste.
  final String? id;
  final String? libelle;
  final int? montant;
  final DateTime? date;
  final Rythme? rythme;
}

/// Les conseils du moment, le plus urgent d'abord. [tous] : même ceux que la personne a mis de côté.
List<Conseil> conseils(Donnees d, DateTime maintenant, {Ecrire f = fcfa, bool tous = false}) {
  if (calculerBilan(d, maintenant) == null) return const [];
  final tout = _Conseiller(d, maintenant, f).tout();
  // Ce qui presse, puis ce qui se prépare, puis les bonnes nouvelles.
  int rang(Conseil c) => c.ton == Ton.attention ? 0 : (c.geste == null ? 2 : 1);
  final ranges = d.reglages!.conseilsRanges, auj = jour(maintenant);
  return [
    for (var r = 0; r < 3; r++)
      for (final c in tout)
        if (rang(c) == r && (tous || !(ranges[c.cle]?.isAfter(auj) ?? false))) c,
  ];
}

class _Conseiller {
  _Conseiller(this.d, this.maintenant, this.f);

  final Donnees d;
  final DateTime maintenant;
  final Ecrire f;

  late final Livre livre = Livre.de(d);
  late final Bilan bilan = calculerBilan(d, maintenant)!;
  late final DateTime auj = bilan.aujourdhui;
  late final List<Attendu> aVenir = attendus(d, maintenant, plusJours(auj, 90));
  late final MoisVu calendrier = MoisVu.de(d, maintenant, moisDePaie(d, maintenant, 0)!);
  late final List<CycleVecu> vecus = cyclesVecus(d, maintenant, nombre: 3);
  late final int? depense = depenseMensuelle(d, maintenant);
  late final int revenu = revenuMensuel(d, maintenant);

  Iterable<Conseil> tout() sync* {
    yield* _retards();
    yield* _tresorerie();
    yield* _bulletins();
    yield* _calebasses();
    yield* _grosses();
    yield* _cagnotte();
    yield* _matelas();
    yield* _objectifs();
    yield* _dettes();
    yield* _creances();
    yield* _recurrentes();
    yield* _sansDate();
    yield* _habitudes();
    yield* _saison();
    yield* _sauvegarde();
    yield* _bravo();
  }

  Iterable<Conseil> _retards() sync* {
    final retards = [for (final a in aVenir) if (a.enRetard(maintenant) && !a.entrant) a];
    if (retards.isEmpty) return;
    final un = retards.length == 1, premier = retards.first;
    yield Conseil(
      cle: 'retards',
      ton: Ton.attention,
      titre: un ? '«\u00A0${premier.libelle}\u00A0» est en retard' : '${retards.length} paiements sont en retard',
      pourquoi: 'Déjà payé\u00A0? Confirme-le, et tes chiffres redeviennent justes. Sinon, commence par le plus ancien.',
      base: '${f(retards.fold(0, (s, a) => s + a.montant))}${un ? '' : ' en tout, le plus ancien'} attendu le ${dateCourte(premier.date)}.',
      bouton: 'Voir ce qui arrive',
      geste: Geste.voirAVenir,
    );
  }

  Iterable<Conseil> _tresorerie() sync* {
    final zero = calendrier.sousZero, manque = bilan.jourDeManque;
    if (zero != null) {
      yield Conseil(
        cle: 'sous-zero',
        ton: Ton.attention,
        titre: 'Tes comptes pourraient être à sec le ${dateCourte(zero)}',
        pourquoi: 'Ce qui doit sortir et ton rythme du quotidien dépassent ce que tu as. Regarde ce qui peut attendre la paie du ${dateCourte(bilan.prochainePaie)}.',
        base: '${f(livre.courant)} sur tes comptes courants, ${f(calendrier.parJour!)} par jour en moyenne. L’argent attendu n’est pas compté.',
        bouton: 'Voir le calendrier',
        geste: Geste.voirCalendrier,
        date: zero,
      );
    } else if (manque != null) {
      yield Conseil(
        cle: 'quotidien',
        ton: Ton.attention,
        titre: 'Vise ${f(bilan.partDuJour)} par jour jusqu’à la paie',
        pourquoi: 'À ton rythme actuel, les calebasses du quotidien seraient vides le ${dateCourte(manque)}. Tu peux aussi y déplacer de l’argent d’une autre calebasse.',
        base: '${f(bilan.moyenne7Jours!.round())} par jour sur les 7 derniers jours\u00A0; ${f(bilan.resteQuotidien)} au quotidien pour ${bilan.joursRestants} ${pluriel(bilan.joursRestants, 'jour')}.',
        bouton: 'Voir mes calebasses',
        geste: Geste.voirCalebasses,
      );
    }
    if (bilan.nonReparti > 0) {
      yield Conseil(
        cle: 'non-reparti',
        ton: Ton.info,
        titre: '${f(bilan.nonReparti)} attendent une place',
        pourquoi: 'De l’argent sans calebasse se dépense sans qu’on le voie. Donne-lui un but, même petit.',
        base: 'Reçu et reporté ce mois-ci, moins ce que tu as déjà réparti.',
        bouton: 'Répartir',
        geste: Geste.voirCalebasses,
      );
    }
  }

  /// Le mois de travail : ce qui a été noté au carnet doit se retrouver sur le bulletin.
  Iterable<Conseil> _bulletins() sync* {
    final travail = [for (final n in d.notes) if (n.genre == GenreNote.travail && !livre.reglee(n)) n];
    for (final fiche in d.fiches) {
      if ((livre.recuParFiche[fiche.id] ?? 0) == 0 || ecartJours(fiche.prevueLe, auj) > 45) continue;
      final siennes = [for (final n in travail) if (notePourFiche(n, fiche)) n];
      if (siennes.isEmpty) continue;
      yield Conseil(
        cle: 'bulletin-${fiche.id}',
        ton: Ton.info,
        titre: 'Vérifie ton bulletin de ${moisEtAnnee(fiche.mois)}',
        pourquoi: 'Tu avais noté\u00A0: ${siennes.take(3).map((n) => '«\u00A0${n.texte}\u00A0»').join(', ')}. Regarde si c’est bien dans ta paie, puis coche la note.',
        base: '${siennes.length} ${pluriel(siennes.length, 'note')} «\u00A0Au travail\u00A0» pour ce mois-là.',
        bouton: 'Ouvrir le bulletin',
        geste: Geste.voirFiche,
        id: fiche.id,
      );
    }
  }

  /// Trois mois de suite, la même calebasse trop petite ou trop grande.
  Iterable<Conseil> _calebasses() sync* {
    if (vecus.length < 3) return;
    for (final c in d.calebasses.where((c) => !c.archivee && c.genre != Genre.epargne && c.prevu > 0)) {
      final v = [for (final x in vecus) ?x.calebasses[c.id]];
      if (v.length < 3 || v.any((x) => x.prevu <= 0)) continue;
      final moyenne = v.fold(0, (s, x) => s + x.depense) ~/ 3;
      final juste = math.max(500, (moyenne + 499) ~/ 500 * 500);
      final petite = !v.any(aSuffi) && juste > c.prevu;
      final grande = c.genre == Genre.quotidien && c.prevu >= 5000 && v.every((x) => x.depense * 2 < x.prevu) && juste < c.prevu;
      if (!petite && !grande) continue;
      yield Conseil(
        cle: '${petite ? 'petite' : 'grande'}-${c.id}',
        ton: petite ? Ton.info : Ton.bien,
        titre: petite ? '«\u00A0${c.nom}\u00A0» est trop petite' : '«\u00A0${c.nom}\u00A0» garde toujours la moitié',
        pourquoi: petite
            ? 'Trois mois de suite, elle n’a pas suffi. La prévoir à sa vraie taille évite de vider les autres.'
            : 'Cet argent dort. Tu peux la prévoir plus petite et envoyer la différence vers un objectif.',
        base: '${f(moyenne)} en moyenne sur trois mois de paie, pour ${f(c.prevu)} prévus.',
        bouton: 'Passer à ${f(juste)}',
        geste: Geste.ajusterCalebasse,
        id: c.id,
        montant: juste,
      );
    }
  }

  Iterable<Conseil> _grosses() sync* {
    if (revenu <= 0) return;
    final a = aVenir.where((a) => !a.entrant && ecartJours(auj, a.date) >= 20 && a.montant * 4 >= revenu && a.origine != OrigineAttendu.dette).firstOrNull;
    if (a == null || d.objectifs.any((o) => !o.clos && o.cible >= a.montant && o.pour != null && ecartJours(o.pour!, a.date).abs() <= 31)) return;
    final fois = (ecartJours(auj, a.date) / 30).ceil();
    yield Conseil(
      cle: 'grosse-${a.id}-${a.date.year}-${a.date.month}',
      ton: Ton.info,
      titre: 'Prépare «\u00A0${a.libelle}\u00A0» dès maintenant',
      pourquoi: 'En ${fois == 1 ? 'une fois' : '$fois fois'}, c’est ${f((a.montant + fois - 1) ~/ fois)} ${fois == 1 ? 'à mettre de côté' : 'par mois'}. Un objectif garde cet argent à l’abri du quotidien.',
      base: '${f(a.montant)} le ${dateCourte(a.date)}, soit ${(a.montant * 100 / revenu).round()}$fine% d’un mois de revenus.',
      bouton: 'Créer l’objectif',
      geste: Geste.creerObjectif,
      libelle: a.libelle,
      montant: a.montant,
      date: a.date,
    );
  }

  Iterable<Conseil> _cagnotte() sync* {
    final a = aVenir.where((a) => a.origine == OrigineAttendu.cagnotte && !a.enRetard(maintenant) && ecartJours(auj, a.date) <= 45).firstOrNull;
    if (a == null) return;
    yield Conseil(
      cle: 'cagnotte-${a.id}',
      ton: Ton.bien,
      titre: 'Ton tour de tontine approche',
      pourquoi: 'Décide avant de la recevoir\u00A0: une part pour un objectif, une part pour une dette, une part pour toi. Ensuite, il te restera des cotisations à payer.',
      base: '${f(a.montant)} attendus le ${dateCourte(a.date)}.',
      bouton: 'Voir mes tontines',
      geste: Geste.voirTontines,
    );
  }

  Iterable<Conseil> _matelas() sync* {
    final mois = depense;
    final cote = argentDeCote(d);
    if (mois == null || cote >= mois || d.objectifs.any((o) => !o.clos && o.cible >= mois)) return;
    final mise = miseDeCote(d, maintenant);
    yield Conseil(
      cle: 'matelas',
      ton: Ton.info,
      titre: 'Commence ton matelas par un mois',
      pourquoi: 'Une panne, une ordonnance, une paie en retard\u00A0: un mois de dépenses d’avance évite d’emprunter.'
          '${mise == null || mise.proposee <= 0 ? '' : ' Tu peux y aller par ${f(mise.proposee)} à la fois.'}',
      base: 'Tu as ${f(cote)} de côté\u00A0; un mois de tes dépenses, c’est ${f(mois)}.',
      bouton: 'Créer l’objectif',
      geste: Geste.creerObjectif,
      libelle: 'Coup dur',
      montant: (mois + 4999) ~/ 5000 * 5000,
    );
  }

  Iterable<Conseil> _objectifs() sync* {
    for (final o in d.objectifs.where((o) => !o.clos)) {
      final s = SuiviObjectif(o, livre);
      final effort = s.effortMensuel(auj), rythme = s.rythme(auj);
      if (effort == null || rythme == null || rythme * 10 >= effort * 9) continue;
      yield Conseil(
        cle: 'objectif-${o.id}',
        ton: Ton.info,
        titre: '«\u00A0${o.nom}\u00A0» demande ${f(effort)} par mois',
        pourquoi: 'C’est l’effort pour tenir ta date. Tu peux l’augmenter, repousser la date, ou viser un peu moins\u00A0: les trois sont de bons choix.',
        base: 'Tu mets ${f(rythme)} par mois en moyenne\u00A0; il manque ${f(s.reste)} pour ${moisEtAnnee(o.pour!)}.',
        bouton: 'Voir mes objectifs',
        geste: Geste.voirObjectifs,
      );
    }
  }

  Iterable<Conseil> _dettes() sync* {
    final dettes = ordreDesDettes(d);
    final charge = _charge(dettes);
    if (revenu > 0 && charge * 3 >= revenu) {
      yield Conseil(
        cle: 'charge-dettes',
        ton: Ton.attention,
        titre: 'Tes dettes prennent beaucoup de place',
        pourquoi: 'Au-delà d’un tiers des revenus, un imprévu suffit à coincer le mois. Évite un nouvel emprunt, et demande à étaler le plus lourd.',
        base: '${f(charge)} de mensualités pour ${f(revenu)} de revenus par mois. Le tiers est un repère courant, pas une règle officielle.',
        bouton: 'Voir mes dettes',
        geste: Geste.voirDettes,
      );
    }
    final chere = dettes.where((s) => s.dette.tauxAnnuel > 0 && s.dette.mensualite != null).firstOrNull;
    if (chere == null) return;
    final plus = math.max(1000, chere.dette.mensualite! ~/ 2500 * 500);
    final gain = gainEnPayantPlus(chere, maintenant, plus);
    if (gain == null || gain.interets < 1000) return;
    yield Conseil(
      cle: 'avance-${chere.dette.id}',
      ton: Ton.info,
      titre: '${f(plus)} de plus par mois, ${gain.mois} mois de dette en moins',
      pourquoi: 'Sur «\u00A0${chere.dette.avec}\u00A0», la dette qui te coûte le plus cher. Demande d’abord si on accepte les paiements en avance, et à quels frais.',
      base: '${f(gain.interets)} d’intérêts en moins, d’après le taux que tu as noté et un reste de ${f(chere.reste)}.',
      bouton: 'Voir mes dettes',
      geste: Geste.voirDettes,
    );
  }

  Iterable<Conseil> _creances() sync* {
    for (final x in d.dettes.where((x) => !x.close && x.sens == SensDette.onMeDoit && x.premiereEcheance == null)) {
      final s = SuiviDette(x, livre);
      if (s.finie || ecartJours(x.debut, auj) < 30) continue;
      yield Conseil(
        cle: 'creance-${x.id}',
        ton: Ton.info,
        titre: 'Mets une date avec ${x.avec}',
        pourquoi: 'De l’argent prêté sans date revient rarement vite. Proposez-vous un jour, même lointain, ou plusieurs petites fois.',
        base: '${f(s.reste)} prêtés depuis le ${dateAvecAnnee(x.debut)}.',
        bouton: 'Voir mes dettes',
        geste: Geste.voirDettes,
      );
    }
  }

  Iterable<Conseil> _recurrentes() sync* {
    for (final x in recurrentes(d, maintenant).take(2)) {
      yield Conseil(
        cle: 'recurrente-${x.libelle.toLowerCase()}',
        ton: Ton.info,
        titre: '«\u00A0${x.libelle}\u00A0» revient régulièrement',
        pourquoi: 'Fais-en une échéance\u00A0: $nomApp la comptera d’avance dans ton calendrier.',
        base: 'Environ ${f(x.montant)}, ${x.fois} fois, ${x.rythme == Rythme.mensuel ? 'à un mois d’écart' : 'chaque semaine'}.',
        bouton: 'En faire une échéance',
        geste: Geste.creerEcheance,
        id: x.calebasseId,
        libelle: x.libelle,
        montant: x.montant,
        date: x.prochaine,
        rythme: x.rythme,
      );
    }
  }

  Iterable<Conseil> _sansDate() sync* {
    if (calendrier.sansDate <= 0 || bilan.joursRestants <= 3) return;
    final c = [
      for (final e in bilan.calebasses)
        if (e.calebasse.genre == Genre.chargeFixe && e.reste > 0 && !e.calebasse.archivee && !aVenir.any((a) => a.calebasseId == e.calebasse.id)) e.calebasse,
    ].firstOrNull;
    if (c == null) return;
    yield Conseil(
      cle: 'sans-date-${c.id}',
      ton: Ton.info,
      titre: 'Donne une date à «\u00A0${c.nom}\u00A0»',
      pourquoi: 'Cette charge du mois n’est ni payée ni datée. Avec une échéance, le calendrier saura quand elle sort.',
      base: '${f(calendrier.sansDate)} de charges fixes sans date ce mois-ci.',
      bouton: 'Créer l’échéance',
      geste: Geste.creerEcheance,
      id: c.id,
      libelle: c.nom,
      montant: c.prevu,
      date: plusJours(auj, 1),
      rythme: Rythme.mensuel,
    );
  }

  Iterable<Conseil> _habitudes() sync* {
    Conseil conseil(String cle, String titre, String pourquoi, String base) =>
        Conseil(cle: cle, ton: Ton.info, titre: titre, pourquoi: pourquoi, base: base, bouton: 'Voir mes dépenses', geste: Geste.voirDepenses);
    final trente = Periode(plusJours(auj, -29), plusJours(auj, 1));
    final s = Depenses(d, trente, maintenant);
    if (revenu > 0 && s.petites * 20 >= revenu && s.nombreDePetites >= 15) {
      yield conseil(
        'petites',
        'Les petites dépenses font ${f(s.petites)}',
        'Une par une, elles ne se voient pas. Choisis celle qui te fait le moins plaisir, et saute-la une fois sur deux.',
        '${s.nombreDePetites} dépenses de ${fcfa(petiteDepense)} ou moins en 30 jours, soit ${(s.petites * 100 / revenu).round()}$fine% de tes revenus.',
      );
    }
    final frais = Synthese(d, trente, maintenant).frais;
    if (frais >= 1000) {
      yield conseil('frais', 'Regroupe tes transferts', 'Un seul envoi plus gros coûte souvent moins que plusieurs petits. Compare avec la grille de ton opérateur.', '${f(frais)} de frais notés en 30 jours.');
    }
    final cher = jourLePlusCher(d, maintenant);
    if (cher != null) {
      yield conseil(
        'jour-cher-${cher.jour}',
        'Le ${joursDeLaSemaine[cher.jour]}, l’argent part plus vite',
        'Décide d’un montant avant de sortir ce jour-là, et laisse le reste à la maison.',
        '${f(cher.moyenne)} en moyenne pour le quotidien, contre ${f(cher.tousLesJours)} tous jours confondus, sur 12 semaines.',
      );
    }
  }

  /// Le mois qui vient avait-il coûté plus cher l'an dernier ?
  Iterable<Conseil> _saison() sync* {
    final habituel = depense;
    if (habituel == null) return;
    final vient = DateTime(auj.year, auj.month + (auj.day > 10 ? 1 : 0));
    final m = moisComplets(d, maintenant, 13).where((m) => m.mois.year == vient.year - 1 && m.mois.month == vient.month).firstOrNull;
    if (m == null || m.depenses * 100 < habituel * 115) return;
    yield Conseil(
      cle: 'saison-${vient.year}-${vient.month}',
      ton: Ton.info,
      titre: 'En ${moisEtAnnee(vient).split(' ').first}, prévois plus large',
      pourquoi: 'L’an dernier, ce mois-là t’avait coûté plus que d’habitude. Ce que tu mets de côté maintenant t’évitera d’emprunter.',
      base: '${f(m.depenses)} en ${moisEtAnnee(m.mois)}, contre ${f(habituel)} par mois ces derniers temps.',
      bouton: 'Voir mes dépenses',
      geste: Geste.voirDepenses,
    );
  }

  Iterable<Conseil> _sauvegarde() sync* {
    final derniere = d.reglages!.derniereSauvegarde;
    if (d.operations.length < 20 || (derniere != null && ecartJours(derniere, auj) <= 30)) return;
    yield Conseil(
      cle: 'sauvegarde',
      ton: Ton.info,
      titre: 'Mets tes données à l’abri',
      pourquoi: 'Tout est sur ce téléphone, et nulle part ailleurs. Un fichier protégé par un mot de passe suffit à tout retrouver.',
      base: derniere == null ? '${d.operations.length} opérations notées, aucune sauvegarde.' : 'Dernière sauvegarde le ${dateAvecAnnee(derniere)}.',
      bouton: 'Sauvegarder',
      geste: Geste.sauvegarder,
    );
  }

  Iterable<Conseil> _bravo() sync* {
    if (vecus.isEmpty) return;
    final c = vecus.last;
    final suivies = [for (final e in c.calebasses.entries) if (e.value.prevu > 0 && livre.calebasses[e.key]?.genre == Genre.quotidien) e.key];
    if (suivies.length < 2 || !suivies.every(c.tenue)) return;
    yield Conseil(
      cle: 'bravo-${c.cycle.id}',
      ton: Ton.bien,
      titre: 'Toutes tes calebasses du quotidien ont tenu',
      pourquoi: 'C’est le plus difficile, et tu l’as fait. Garde les mêmes montants ce mois-ci.',
      base: '${suivies.length} calebasses, du ${dateCourte(c.cycle.debut)} au ${dateCourte(plusJours(c.fin, -1))}.',
    );
  }
}

/// Une note « Au travail » concerne la fiche de son mois : celle que l'on a reliée, sinon celle du même mois civil.
bool notePourFiche(NoteFinanciere n, Fiche f) {
  if (n.genre != GenreNote.travail) return false;
  final reliee = n.idDe(CibleLien.fiche);
  return reliee != null ? reliee == f.id : n.date.year == f.mois.year && n.date.month == f.mois.month;
}
