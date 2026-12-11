/// Ce qui sert à tous les formulaires : feuilles, lignes à toucher, puces, dates, confirmations, refus expliqués.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'clavier.dart';
import 'elements.dart';
import 'icones.dart';
import 'montant.dart';

/// Une feuille qui monte du bas de l'écran.
Future<T?> ouvrirFeuille<T>(BuildContext context, WidgetBuilder contenu) =>
    showModalBottomSheet<T>(context: context, isScrollControlled: true, useSafeArea: true, builder: contenu);

/// Lance une action ; si elle est refusée, explique pourquoi. Rend vrai si elle a réussi.
Future<bool> agir(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on Refus catch (e) {
    if (context.mounted) await dire(context, e.message);
    return false;
  } on EcritureImpossible {
    return false; // L'alerte est déjà à l'écran.
  }
}

Future<void> dire(BuildContext context, String message, {String titre = 'Pas possible'}) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titre),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('D’accord'))],
      ),
    );

Future<bool> confirmer(BuildContext context, {required String titre, required String texte, String oui = 'Confirmer', String non = 'Annuler', bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titre),
        content: SingleChildScrollView(child: Text(texte)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(non)),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(oui, style: danger ? TextStyle(color: context.palette.piment) : null),
          ),
        ],
      ),
    ) ??
    false;

/// Montre qu'un travail long est en cours, et empêche de toucher à autre chose pendant ce temps.
Future<T> patienter<T>(BuildContext context, String texte, Future<T> Function() travail) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final attente = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [const CircularProgressIndicator(), const SizedBox(width: 20), Expanded(child: Text(texte))]),
      ),
    ),
  );
  nav.push(attente);
  try {
    return await travail();
  } finally {
    if (attente.isActive) nav.removeRoute(attente);
  }
}

void annoncer(BuildContext context, String texte, {String? action, VoidCallback? surAction}) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
    content: Text(texte),
    // Sans ceci, un message avec un bouton resterait à l'écran jusqu'à ce qu'on le touche.
    persist: false,
    action: action == null ? null : SnackBarAction(label: action, onPressed: surAction!),
  ));

/// Un formulaire dans une feuille : titre, champs qui défilent, bouton toujours visible.
class FeuilleFormulaire extends StatelessWidget {
  const FeuilleFormulaire({super.key, required this.titre, this.sousTitre, required this.children, this.bouton, this.surValider, this.retirer, this.surRetirer});

  final String titre;
  final String? sousTitre;
  final List<Widget> children;
  final String? bouton;
  final VoidCallback? surValider;

  /// Une action rare et sérieuse, au pied du formulaire.
  final String? retirer;
  final VoidCallback? surRetirer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
                Semantics(header: true, child: Text(titre, style: manrope(21, graisse: 780, couleur: p.texte, espacement: -0.3))),
                if (sousTitre != null)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(sousTitre!, style: manrope(14, couleur: p.texteDoux, hauteur: 1.4))),
                const SizedBox(height: 14),
                ...children,
                if (retirer != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextButton(onPressed: surRetirer, child: Text(retirer!, style: TextStyle(color: p.piment))),
                  ),
              ],
            ),
          ),
          if (bouton != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: FilledButton(onPressed: surValider, child: Text(bouton!, textAlign: TextAlign.center)),
            ),
        ],
      ),
    );
  }
}

class EtiquetteChamp extends StatelessWidget {
  const EtiquetteChamp(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(texte, style: manrope(13.5, graisse: 680, couleur: context.palette.texteDoux)));
}

/// Une ligne à toucher : ce que c'est à gauche, sa valeur à droite.
class LigneChamp extends StatelessWidget {
  const LigneChamp({super.key, required this.icone, required this.titre, required this.valeur, required this.surAppui, this.montant = false, this.aide});

  final IconData icone;
  final String titre;
  final String valeur;
  final VoidCallback? surAppui;
  final bool montant;
  final String? aide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: p.surfaceRelevee,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: surAppui,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Icon(icone, size: 22, color: p.texteDoux),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titre, style: manrope(15, graisse: 620, couleur: p.texte)),
                      if (aide != null) Text(aide!, style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.35)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.42),
                  child: Text(
                    valeur,
                    textAlign: TextAlign.end,
                    style: montant ? fraunces(18, couleur: p.texte) : manrope(14.5, graisse: 650, couleur: p.texte),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Des puces à choix unique, sur plusieurs lignes ou à faire défiler.
class ChoixPuces<T> extends StatelessWidget {
  const ChoixPuces({super.key, required this.valeurs, required this.choisie, required this.libelle, required this.surChoix, this.icone, this.defile = false, this.marges = EdgeInsets.zero});

  final List<T> valeurs;
  final T? choisie;
  final String Function(T) libelle;
  final String Function(T)? icone;
  final ValueChanged<T> surChoix;
  final bool defile;
  final EdgeInsets marges;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget puce(T v) {
      final actif = v == choisie;
      return ChoiceChip(
        selected: actif,
        avatar: icone == null ? null : Icon(iconeDe(icone!(v)), size: 18, color: actif ? p.surBissap : p.texteDoux),
        label: Text(libelle(v)),
        labelStyle: manrope(14, graisse: 650, couleur: actif ? p.surBissap : p.texte),
        onSelected: (_) {
          HapticFeedback.selectionClick();
          surChoix(v);
        },
      );
    }

    if (!defile) return Padding(padding: marges, child: Wrap(spacing: 8, runSpacing: 4, children: [for (final v in valeurs) puce(v)]));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: marges,
      child: Row(children: [for (final (i, v) in valeurs.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 8), child: puce(v))]),
    );
  }
}

/// Un montant au pavé, dans une feuille.
Future<int?> demanderMontant(BuildContext context, {required String titre, int initial = 0, String bouton = 'Valider', int? maximum, bool zeroPossible = false}) {
  var valeur = initial;
  return ouvrirFeuille<int>(
    context,
    (context) => StatefulBuilder(
      builder: (context, setState) {
        final p = context.palette;
        final trop = maximum != null && valeur > maximum;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titre, style: manrope(19, graisse: 760, couleur: p.texte), textAlign: TextAlign.center),
              const SizedBox(height: 14),
              Center(child: FittedBox(child: Montant(valeur, taille: 50, couleur: trop ? p.piment : p.texte, toujoursVisible: true))),
              if (maximum != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Au plus ${fcfa(maximum)}', textAlign: TextAlign.center, style: manrope(13, couleur: trop ? p.piment : p.texteDoux)),
                ),
              const SizedBox(height: 16),
              ClavierMontant(valeur: valeur, surChangement: (v) => setState(() => valeur = v)),
              const SizedBox(height: 14),
              FilledButton(onPressed: (valeur > 0 || zeroPossible) && !trop ? () => Navigator.pop(context, valeur) : null, child: Text(bouton)),
            ],
          ),
        );
      },
    ),
  );
}

Future<DateTime?> demanderDate(BuildContext context, {required DateTime initiale, required DateTime premiere, required DateTime derniere, String? aide}) {
  DateTime borner(DateTime d) => d.isBefore(premiere) ? premiere : (d.isAfter(derniere) ? derniere : d);
  return showDatePicker(
    context: context,
    initialDate: borner(jour(initiale)),
    firstDate: jour(premiere),
    lastDate: jour(derniere),
    helpText: aide,
  );
}

Future<String?> demanderTexte(BuildContext context, {required String titre, String initial = '', String? indice, String bouton = 'Enregistrer'}) async {
  final controleur = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titre),
      content: TextField(
        controller: controleur,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: indice),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        TextButton(onPressed: () => Navigator.pop(context, controleur.text), child: Text(bouton)),
      ],
    ),
  );
}

/// Un taux en pourcentage, tapé « 8,5 », rendu en points de base (850).
Future<int?> demanderTaux(BuildContext context, {required String titre, int initial = 0}) async {
  final texte = await demanderTexte(context, titre: titre, initial: initial == 0 ? '' : lireTaux(initial), indice: 'Par exemple 8,5', bouton: 'Valider');
  return texte == null ? null : tauxDepuis(texte);
}

String lireTaux(int pointsDeBase) {
  final centiemes = (pointsDeBase % 100).toString().padLeft(2, '0').replaceFirst(RegExp(r'0+$'), '');
  return '${pointsDeBase ~/ 100}${centiemes.isEmpty ? '' : ',$centiemes'}';
}

/// Sans passer par un nombre à virgule : « 5,5 » donne exactement 550.
int? tauxDepuis(String texte) {
  final m = RegExp(r'^(\d{1,3})(?:[.,](\d{1,2}))?\s*%?$').firstMatch(texte.trim());
  return m == null ? null : int.parse(m[1]!) * 100 + int.parse((m[2] ?? '').padRight(2, '0'));
}

/// « Aujourd'hui », « Hier » ou la date entière.
String jourFamilier(DateTime d, DateTime maintenant) => switch (ecartJours(d, maintenant)) {
      0 => 'Aujourd’hui',
      1 => 'Hier',
      -1 => 'Demain',
      _ => majuscule(d.year == maintenant.year ? dateLongue(d) : dateAvecAnnee(d)),
    };

/// Une réglette : son nom à gauche, ce qu'elle vaut à droite.
class Curseur extends StatelessWidget {
  const Curseur(this.titre, this.valeur, this.min, this.max, this.pas, this.lu, this.surChangement, {super.key});
  final String titre;
  final int valeur;
  final int min;
  final int max;
  final int pas;
  final String lu;
  final ValueChanged<int> surChangement;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeuxBouts(
            Text(titre, style: manrope(14.5, graisse: 640, couleur: p.texte)),
            Text(lu, style: manrope(14.5, graisse: 720, couleur: p.texte)),
          ),
          Slider(
            value: valeur.clamp(min, max).toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: (max - min) ~/ pas,
            label: lu,
            semanticFormatterCallback: (_) => '$titre\u00A0: $lu',
            onChanged: (v) => surChangement((v / pas).round() * pas),
          ),
        ],
      ),
    );
  }
}
