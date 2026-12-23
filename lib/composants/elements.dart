/// Petits éléments partagés : titres de section, bandeaux, lignes d'opération, frise pyrogravée.
library;

import 'package:material_ui/material_ui.dart';

import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/regles.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'argent.dart';
import 'icones.dart';
import 'rebord.dart';

class TitreSection extends StatelessWidget {
  const TitreSection(this.texte, {super.key, this.action, this.surAction});

  final String texte;
  final String? action;
  final VoidCallback? surAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 30, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Etiquette(),
                const SizedBox(height: 9),
                Semantics(header: true, child: Text(texte, style: fraunces(21, graisse: 600, couleur: p.texte, hauteur: 1.15))),
              ],
            ),
          ),
          if (action != null) Flexible(child: TextButton(onPressed: surAction, child: Text(action!, maxLines: 1, overflow: TextOverflow.ellipsis))),
        ],
      ),
    );
  }
}

/// Un nom à gauche, sa valeur à droite ; la valeur passe dessous quand la place manque.
class DeuxBouts extends StatelessWidget {
  const DeuxBouts(this.gauche, this.droite, {super.key});
  final Widget gauche;
  final Widget droite;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 2, children: [gauche, droite]),
      );
}

/// Une surface posée sur le fond : bord doux, pas d'ombre dure.
class Carte extends StatelessWidget {
  const Carte({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.couleur, this.surAppui});

  final Widget child;
  final EdgeInsets padding;
  final Color? couleur;
  final VoidCallback? surAppui;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const rayon = BorderRadius.all(Radius.circular(24));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: rayon,
        boxShadow: [if (!p.sombre) BoxShadow(color: p.pyrogravure.withValues(alpha: 0.09), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Material(
        color: couleur ?? p.surface,
        borderRadius: rayon,
        child: InkWell(
          onTap: surAppui,
          borderRadius: rayon,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(borderRadius: rayon, border: p.sombre ? Border.all(color: p.filet) : null),
            child: child,
          ),
        ),
      ),
    );
  }
}

class PastilleIcone extends StatelessWidget {
  const PastilleIcone(this.icone, {super.key, this.taille = 42, this.couleur});

  final String icone;
  final double taille;
  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(color: p.miel.withValues(alpha: p.sombre ? 0.18 : 0.22), borderRadius: BorderRadius.circular(taille * 0.36)),
      child: Icon(iconeDe(icone), size: taille * 0.52, color: couleur ?? (p.sombre ? p.miel : p.mielProfond)),
    );
  }
}

/// Comment une opération se présente : son icône, son titre, et dans quel sens va l'argent.
class VueOperation {
  factory VueOperation(Operation o, Livre livre) {
    final calebasse = livre.calebasses[o.calebasseId];
    final compte = livre.comptes[o.compteId]?.nom ?? '';
    final vers = livre.comptes[o.versCompteId]?.nom ?? '';
    final (icone, nom, sens) = switch (o.type) {
      TypeOperation.depense when o.parts.isNotEmpty => (Icons.call_split_rounded, 'Dépense partagée', -1),
      TypeOperation.depense => (iconeDe(calebasse?.icone ?? 'autre'), livre.nomDuPoste(o.calebasseId, o.sousPointId) ?? 'Dépense', -1),
      TypeOperation.revenu => (Icons.south_west_rounded, 'Revenu', 1),
      TypeOperation.salaire => (Icons.payments_rounded, 'Salaire', 1),
      TypeOperation.transfert => (Icons.swap_horiz_rounded, '$compte vers $vers', 0),
      TypeOperation.remboursement => (Icons.undo_rounded, 'Remboursement', 1),
      TypeOperation.ajustement => (Icons.tune_rounded, 'Correction de solde', o.entrant ? 1 : -1),
      TypeOperation.dette => (Icons.handshake_rounded, 'Dette', o.entrant ? 1 : -1),
      TypeOperation.tontine => (Icons.groups_rounded, o.entrant ? 'Cagnotte reçue' : 'Cotisation de tontine', o.entrant ? 1 : -1),
    };
    final titre = o.note.isEmpty ? nom : o.note;
    final detail = [
      if (o.note.isNotEmpty && o.note != nom) nom,
      if (o.parts.isNotEmpty) [for (final id in o.parts.keys) livre.calebasses[id]?.nom ?? ''].join(', '),
      if (o.frais > 0) 'frais ${fcfa(o.frais)}',
    ];
    return VueOperation._(icone, titre, detail, sens, compte);
  }

  const VueOperation._(this.icone, this.titre, this.details, this.sens, this.compte);

  final IconData icone;
  final String titre;
  final List<String> details;

  /// 1 : l'argent rentre ; −1 : il sort ; 0 : il change de place.
  final int sens;
  final String compte;
}

class LigneOperation extends StatelessWidget {
  const LigneOperation({super.key, required this.operation, this.surAppui, this.avecDate = false});

  final Operation operation;
  final VoidCallback? surAppui;
  final bool avecDate;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final livre = PorteeEtat.de(context).livre;
    final vue = VueOperation(operation, livre);
    final plusieursComptes = livre.donnees.comptes.length > 1 && operation.type != TypeOperation.transfert;
    final sous = [
      avecDate ? '${jourEtMois(operation.date)}, ${heure(operation.date)}' : heure(operation.date),
      if (!context.masque) ...vue.details else if (vue.details.isNotEmpty) vue.details.first,
      if (plusieursComptes) vue.compte,
    ].join(' · ');
    final rentre = vue.sens > 0;
    final montant = Text(
      context.masque ? montantCache : '${vue.sens < 0 ? '−' : rentre ? '+' : ''}${fcfa(operation.montant)}',
      semanticsLabel: '${vue.sens < 0 ? 'sortie de ' : rentre ? 'entrée de ' : ''}${context.dit(operation.montant)}',
      style: fraunces(17, graisse: 600, couleur: rentre ? p.nere : vue.sens == 0 ? p.texteDoux : p.texte),
    );
    return InkWell(
      onTap: surAppui,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: (rentre ? p.nere : vue.sens == 0 ? p.pyrogravure : p.miel).withValues(alpha: p.sombre ? 0.17 : 0.18),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(vue.icone, size: 22, color: rentre ? p.nere : vue.sens == 0 ? p.texteDoux : (p.sombre ? p.miel : p.mielProfond)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vue.titre, style: manrope(15.5, graisse: 650, couleur: p.texte), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(sous, style: manrope(12.5, couleur: p.texteDoux), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (context.grandTexte) Padding(padding: const EdgeInsets.only(top: 4), child: montant),
                ],
              ),
            ),
            if (!context.grandTexte) ...[const SizedBox(width: 10), montant],
          ],
        ),
      ),
    );
  }
}

/// Une phrase pour un endroit encore vide, et quoi faire pour le remplir.
class Vide extends StatelessWidget {
  const Vide(this.texte, {super.key, this.action, this.surAction});

  final String texte;
  final String? action;
  final VoidCallback? surAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(texte, style: manrope(14.5, couleur: context.palette.texteDoux, hauteur: 1.45)),
            if (action != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: OutlinedButton.icon(onPressed: surAction, icon: const Icon(Icons.add_rounded), label: Text(action!)),
              ),
          ],
        ),
      );
}

class Bandeau extends StatelessWidget {
  const Bandeau({super.key, required this.icone, required this.texte, this.action, this.surAction, this.alerte = false});

  final IconData icone;
  final String texte;
  final String? action;
  final VoidCallback? surAction;
  final bool alerte;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const rayon = BorderRadius.all(Radius.circular(18));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: alerte ? p.piment.withValues(alpha: p.sombre ? 0.16 : 0.08) : p.surface,
        borderRadius: rayon,
        border: p.sombre || alerte ? Border.all(color: (alerte ? p.piment : p.filet).withValues(alpha: alerte ? 0.35 : 1)) : null,
        boxShadow: [if (!p.sombre && !alerte) BoxShadow(color: p.pyrogravure.withValues(alpha: 0.08), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: ClipRRect(
        borderRadius: rayon,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (alerte) Container(width: 5, color: p.piment) else const Rebord(epaisseur: 6, vertical: true),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                  child: Row(
                    children: [
                      Icon(icone, color: alerte ? p.piment : (p.sombre ? p.miel : p.mielProfond)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(texte, style: manrope(14, graisse: 600, couleur: p.texte, hauteur: 1.35))),
                      if (action != null) Flexible(child: TextButton(onPressed: surAction, child: Text(action!, maxLines: 1, overflow: TextOverflow.ellipsis))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une frise pyrogravée, immobile : zigzag et points, comme les traits brûlés d'une calebasse.
class Frise extends StatelessWidget {
  const Frise({super.key, this.hauteur = 12});

  final double hauteur;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(double.infinity, hauteur), painter: _PeintreFrise(context.palette));
}

class _PeintreFrise extends CustomPainter {
  _PeintreFrise(this.p);

  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..color = p.pyrogravure.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.clipRect(Offset.zero & size);
    final pas = size.height;
    final chemin = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += pas) {
      chemin.lineTo(x + pas / 2, 0);
      chemin.lineTo(x + pas, size.height);
    }
    canvas.drawPath(chemin, trait);
    final point = Paint()..color = p.pyrogravure.withValues(alpha: 0.35);
    for (var x = pas; x < size.width; x += pas) {
      canvas.drawCircle(Offset(x, size.height * 0.72), 1.2, point);
    }
  }

  @override
  bool shouldRepaint(_PeintreFrise ancien) => ancien.p != p;
}
