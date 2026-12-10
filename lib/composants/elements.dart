/// Petits éléments partagés : titres de section, bandeaux, lignes d'opération, frise pyrogravée.
library;

import 'package:material_ui/material_ui.dart';

import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../theme/theme.dart';
import 'icones.dart';

class TitreSection extends StatelessWidget {
  const TitreSection(this.texte, {super.key, this.action, this.surAction});

  final String texte;
  final String? action;
  final VoidCallback? surAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 12, 10),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(texte, style: manrope(18, graisse: 750, couleur: p.texte, espacement: -0.2)))),
          if (action != null) TextButton(onPressed: surAction, child: Text(action!)),
        ],
      ),
    );
  }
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
    return Material(
      color: couleur ?? p.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: surAppui,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: p.filet)),
          child: child,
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

class LigneOperation extends StatelessWidget {
  const LigneOperation({super.key, required this.operation, required this.calebasse, this.surAppui, this.avecDate = false});

  final Operation operation;
  final Calebasse? calebasse;
  final VoidCallback? surAppui;
  final bool avecDate;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final titre = operation.note.isNotEmpty ? operation.note : (calebasse?.nom ?? (operation.estDepense ? 'Dépense' : 'Revenu'));
    final sous = [
      if (operation.note.isNotEmpty && calebasse != null) calebasse!.nom,
      if (!operation.estDepense) 'Revenu',
      avecDate ? '${jourEtMois(operation.date)}, ${heure(operation.date)}' : heure(operation.date),
    ].join(' · ');
    return InkWell(
      onTap: surAppui,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            operation.estDepense
                ? PastilleIcone(calebasse?.icone ?? 'autre')
                : Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: p.nere.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                    child: Icon(Icons.south_west_rounded, color: p.nere),
                  ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre, style: manrope(15.5, graisse: 650, couleur: p.texte), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(sous, style: manrope(12.5, couleur: p.texteDoux), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${operation.estDepense ? '−' : '+'}${fcfa(operation.montant)}',
              style: fraunces(17, graisse: 600, couleur: operation.estDepense ? p.texte : p.nere),
            ),
          ],
        ),
      ),
    );
  }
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
    final couleur = alerte ? p.piment : p.mielProfond;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: p.sombre ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: couleur.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icone, color: alerte ? p.piment : (p.sombre ? p.miel : p.mielProfond)),
          const SizedBox(width: 12),
          Expanded(child: Text(texte, style: manrope(14, graisse: 600, couleur: p.texte, hauteur: 1.35))),
          if (action != null) TextButton(onPressed: surAction, child: Text(action!)),
        ],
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
