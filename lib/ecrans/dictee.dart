/// Noter à la voix : on parle, Arzèka montre ce qu'il a compris, ligne par ligne, et l'on valide.
/// Sans micro (iPhone, web, téléphone sans service vocal), la même feuille se remplit avec le micro du clavier.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/ondes.dart';
import '../domaine/calculs.dart';
import '../domaine/dictee.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/verifications.dart' show premierJour;
import '../donnees/fichiers.dart';
import '../donnees/voix.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'calebasses.dart';
import 'saisie.dart';

Future<void> ouvrirDictee(BuildContext context) => ouvrirFeuille<void>(context, (_) => const FeuilleDictee());

class FeuilleDictee extends StatefulWidget {
  const FeuilleDictee({super.key});

  @override
  State<FeuilleDictee> createState() => _FeuilleDicteeState();
}

class _FeuilleDicteeState extends State<FeuilleDictee> {
  late final EtatApp _etat = PorteeEtat.lire(context);
  final _texte = TextEditingController();
  final _champ = FocusNode();
  EtatVoix? _voix;
  bool _pret = false;
  bool _ecoute = false;
  double _niveau = 0;
  String? _souci;
  StreamSubscription<EvenementVoix>? _abonnement;
  List<LigneDictee> _lignes = const [];

  /// Les lignes que la personne a retirées, par leur rang.
  final Set<int> _ecartees = {};
  bool _enCours = false;

  @override
  void initState() {
    super.initState();
    Voix.etat().then((v) {
      if (!mounted) return;
      setState(() {
        _voix = v;
        _pret = true;
      });
      // Sans micro géré par Arzèka, le clavier s'ouvre : son micro dicte aussi.
      if (v == null || v.rien) _champ.requestFocus();
    });
  }

  @override
  void dispose() {
    _abonnement?.cancel();
    if (_ecoute) Voix.annuler();
    _texte.dispose();
    _champ.dispose();
    super.dispose();
  }

  void _lire(String texte) => setState(() {
        _lignes = lireDictee(texte, _etat.donnees, _etat.maintenant);
        _ecartees.clear();
      });

  Future<void> _basculer() async {
    if (_ecoute) {
      await Voix.arreter();
      return;
    }
    final v = _voix;
    if (v == null || v.rien) return _champ.requestFocus();
    var surAppareil = v.surAppareil;
    if (!surAppareil && !await _accepterLeService()) return _champ.requestFocus();
    if (!mounted) return;
    final verrou = Services.de(context).verrou;
    setState(() => _souci = null);
    _abonnement ??= Voix.evenements().listen(_entendre);
    final reponse = await verrou.enChoisissant(() => Voix.ecouter(surAppareil: surAppareil));
    if (!mounted) return;
    switch (reponse) {
      case 'ecoute':
        HapticFeedback.lightImpact();
        setState(() {
          _ecoute = true;
          _niveau = 0;
        });
      case 'permission-refusee':
        setState(() => _souci = 'Sans le micro, tu peux toujours écrire, ou dicter avec le micro du clavier.');
      default:
        setState(() => _souci = 'Le micro ne peut pas écouter sur ce téléphone. Écris-le, ou dicte avec le micro du clavier.');
    }
  }

  /// Le téléphone n'écoute pas hors connexion : son service vocal peut envoyer la voix sur Internet. On le dit avant.
  Future<bool> _accepterLeService() async {
    final r = _etat.reglages!;
    if (r.voixDuTelephone) return true;
    final oui = await confirmer(
      context,
      titre: 'Écouter avec le service du téléphone\u00A0?',
      texte: 'Ce téléphone ne sait pas reconnaître la voix sans Internet. Son service vocal (souvent celui de Google) '
          'peut envoyer ce que tu dis sur ses serveurs pour l’écrire. Arzèka, elle, ne reçoit que le texte et n’a pas accès à Internet.\n\n'
          'Tu peux aussi écrire, ou dicter avec le micro du clavier.',
      oui: 'Utiliser ce service',
      non: 'Écrire plutôt',
    );
    if (oui && mounted) await agir(context, () => _etat.modifierReglages(r.copyWith(voixDuTelephone: true)));
    return oui;
  }

  void _entendre(EvenementVoix e) {
    if (!mounted) return;
    switch (e) {
      case Niveau(:final valeur):
        setState(() => _niveau = valeur);
      case Partiel(:final texte) when texte.isNotEmpty:
        _texte.text = texte;
        _lire(texte);
      case Entendu(:final texte):
        _texte.text = texte;
        _lire(texte);
        setState(() => _ecoute = false);
      case ErreurVoix():
        setState(() {
          _ecoute = false;
          _souci = e.message;
        });
        // Le français hors connexion manque : le service du téléphone reste possible, avec l'accord de la personne.
        if (e.langueAbsente && (_voix?.systeme ?? false)) _voix = EtatVoix(surAppareil: false, systeme: true);
      case FinVoix():
        setState(() => _niveau = 0);
      case Partiel():
    }
  }

  List<(int, LigneDictee)> get _choisies => [for (final (i, l) in _lignes.indexed) if (!_ecartees.contains(i) && l.prete) (i, l)];

  Future<void> _noter() async {
    final messager = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final discret = context.masque;
    setState(() => _enCours = true);
    final notees = <Operation>[];
    final ok = await agir(context, () async {
      for (final (_, l) in _choisies) {
        final date = jour(l.date) == jour(_etat.maintenant) ? _etat.maintenant : DateTime(l.date.year, l.date.month, l.date.day, 12);
        notees.add(l.revenu
            ? await _etat.noterRevenu(montant: l.montant!, compteId: l.compteId, note: l.libelle, date: date)
            : await _etat.noterDepense(montant: l.montant!, calebasseId: l.calebasseId, sousPointId: l.sousPointId, compteId: l.compteId, note: l.libelle, date: date));
      }
    });
    if (!mounted) return;
    if (!ok) {
      // Ce qui est déjà noté reste noté : la liste ne garde que le reste.
      setState(() {
        _enCours = false;
        for (final (i, _) in _choisies.take(notees.length)) {
          _ecartees.add(i);
        }
      });
      return;
    }
    HapticFeedback.mediumImpact();
    nav.pop();
    final total = notees.fold(0, (s, o) => s + o.montant);
    messager
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        persist: false,
        content: Text('Noté\u00A0: ${notees.length} ${pluriel(notees.length, 'ligne')}${discret ? '' : ', ${fcfa(total)}'}'),
        action: SnackBarAction(label: 'Annuler', onPressed: () async {
          for (final o in notees) {
            await _etat.supprimerOperation(o.id);
          }
        }),
      ));
  }

  @override
  Widget build(BuildContext context) {
    PorteeEtat.de(context);
    final p = context.palette;
    final micro = _pret && _voix != null && !_voix!.rien;
    final nombre = _choisies.length;
    final total = _choisies.fold(0, (s, x) => s + x.$2.montant!);
    final clavier = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              children: [
                Semantics(header: true, child: Text('Dis-le, Arzèka l’écrit', style: manrope(21, graisse: 780, couleur: p.texte, espacement: -0.3))),
                const SizedBox(height: 4),
                Text('«\u00A0Deux mille cinq cents au marché et trois mille d’essence\u00A0». Plusieurs dépenses d’un coup, un jour («\u00A0hier\u00A0»), un compte («\u00A0Orange Money\u00A0»).',
                    style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.4)),
                if (micro && !clavier)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(child: OndesGravees(niveau: _niveau, actif: _ecoute, surAppui: _basculer, taille: MediaQuery.sizeOf(context).height < 700 ? 170 : 210)),
                  ),
                if (micro && !clavier)
                  Text(
                    _ecoute ? 'Je t’écoute…' : (_voix!.surAppareil ? 'Touche le micro. L’écoute se fait dans le téléphone.' : 'Touche le micro.'),
                    textAlign: TextAlign.center,
                    style: manrope(13, graisse: 620, couleur: p.texteDoux),
                  ),
                if (_souci != null)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text(_souci!, textAlign: TextAlign.center, style: manrope(13.5, graisse: 620, couleur: p.piment, hauteur: 1.4))),
                const SizedBox(height: 12),
                TextField(
                  controller: _texte,
                  focusNode: _champ,
                  onChanged: _lire,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: micro ? 'Ou écris-le ici' : 'Écris-le, ou touche le micro du clavier',
                    prefixIcon: const Icon(Icons.record_voice_over_rounded),
                  ),
                ),
                for (final (i, l) in _lignes.indexed)
                  _CarteLigne(
                    ligne: l,
                    gardee: !_ecartees.contains(i),
                    surGarde: (oui) => setState(() => oui ? _ecartees.remove(i) : _ecartees.add(i)),
                    surChange: (n) => setState(() => _lignes = [for (final (j, x) in _lignes.indexed) j == i ? n : x]),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: FilledButton(
              onPressed: nombre == 0 || _enCours || _ecoute ? null : _noter,
              child: Text(nombre == 0 ? 'Rien à noter pour l’instant' : 'Noter $nombre ${pluriel(nombre, 'ligne')}, ${context.f(total)}'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ce qu'Arzèka a compris d'un morceau de phrase. Tout se corrige d'un toucher.
class _CarteLigne extends StatelessWidget {
  const _CarteLigne({required this.ligne, required this.gardee, required this.surGarde, required this.surChange});

  final LigneDictee ligne;
  final bool gardee;
  final ValueChanged<bool> surGarde;
  final ValueChanged<LigneDictee> surChange;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final l = ligne;
    final points = l.revenu ? const <SousPoint>[] : etat.sousPointsDe(l.calebasseId);
    final souci = switch (l.etat) {
      EtatLigne.futur => 'Ce jour n’est pas encore arrivé\u00A0: note-le plutôt dans le carnet.',
      EtatLigne.tropTot => 'Ce jour est avant le début d’Arzèka.',
      EtatLigne.sansMontant => 'Quelle somme\u00A0? Touche le montant.',
      EtatLigne.prete when !l.revenu && l.calebasseId == null => 'Dans quelle calebasse\u00A0?',
      _ => null,
    };
    Widget puce(IconData icone, String texte, VoidCallback? surAppui) => ActionChip(avatar: Icon(icone, size: 18, color: p.texteDoux), label: Text(texte), onPressed: surAppui);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AnimatedOpacity(
        opacity: gardee ? 1 : 0.45,
        duration: context.calme ? Duration.zero : const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 10),
          decoration: BoxDecoration(color: p.surfaceRelevee, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Checkbox(value: gardee && l.prete, onChanged: l.prete ? (v) => surGarde(v ?? false) : null, activeColor: p.bissapPlein),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final t = await demanderTexte(context, titre: 'Libellé', initial: l.libelle);
                      if (t != null) surChange(l.copyWith(libelle: t.trim()));
                    },
                    child: Text(l.libelle.isEmpty ? (l.revenu ? 'Argent reçu' : 'Dépense') : l.libelle, style: manrope(15.5, graisse: 680, couleur: p.texte)),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () async {
                    final v = await demanderMontant(context, titre: l.libelle.isEmpty ? 'Combien\u00A0?' : l.libelle, initial: l.montant ?? 0);
                    if (v != null) surChange(l.copyWith(montant: v));
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      l.montant == null ? '? F' : '${l.revenu ? '+' : '−'}${fcfa(l.montant!)}',
                      style: fraunces(18, graisse: 600, couleur: l.montant == null ? p.piment : (l.revenu ? p.nere : p.texte)),
                    ),
                  ),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Wrap(spacing: 8, runSpacing: 0, children: [
                  puce(Icons.event_rounded, jourFamilier(l.date, etat.maintenant), () async {
                    final d = await demanderDate(context, initiale: l.date, premiere: premierJour(etat.donnees) ?? etat.maintenant, derniere: etat.maintenant, aide: 'Quel jour\u00A0?');
                    if (d != null) surChange(l.copyWith(date: d));
                  }),
                  puce(l.revenu ? Icons.south_west_rounded : Icons.north_east_rounded, l.revenu ? 'Reçu' : 'Dépensé', () => surChange(l.copyWith(revenu: !l.revenu, calebasseId: () => null, sousPointId: () => null))),
                  if (!l.revenu)
                    puce(l.calebasseId == null ? Icons.water_drop_outlined : iconeDe(etat.calebasse(l.calebasseId)?.icone ?? 'autre'), etat.calebasse(l.calebasseId)?.nom ?? 'Calebasse', () async {
                      final c = await choisirCalebasse(context, titre: 'Dans quelle calebasse\u00A0?');
                      if (c != null) surChange(l.copyWith(calebasseId: () => c.id, sousPointId: () => null));
                    }),
                  if (etat.comptesCourants.length > 1)
                    puce(Icons.account_balance_wallet_rounded, etat.compte(l.compteId)?.nom ?? etat.compte(etat.compteHabituel)!.nom, () async {
                      final c = await choisirDans<Compte>(context, titre: 'Avec quel compte\u00A0?', valeurs: etat.comptesCourants, libelle: (c) => c.nom, icone: (c) => c.type.icone);
                      if (c != null) surChange(l.copyWith(compteId: () => c.id));
                    }),
                ]),
              ),
              if (points.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 10, top: 2),
                  child: ChoixPuces<SousPoint?>(
                    defile: true,
                    valeurs: [null, ...points],
                    choisie: points.where((x) => x.id == l.sousPointId).firstOrNull,
                    libelle: (x) => x?.nom ?? 'Sans précision',
                    surChoix: (x) => surChange(l.copyWith(sousPointId: () => x?.id)),
                  ),
                ),
              if (souci != null)
                Padding(padding: const EdgeInsets.fromLTRB(12, 6, 0, 0), child: Text(souci, style: manrope(13, graisse: 620, couleur: p.piment))),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 0, 0),
                child: Text('Entendu\u00A0: «\u00A0${l.texte}\u00A0»', style: manrope(12, couleur: p.texteDoux), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
