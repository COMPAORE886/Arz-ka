/// Les reçus et bulletins joints : vignettes, affichage des images, copie des PDF vers le téléphone.
library;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../composants/formulaire.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';

class RangeePieces extends StatelessWidget {
  const RangeePieces(this.pieces, {super.key});
  final List<Piece> pieces;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final x in pieces)
          InputChip(
            avatar: Icon(x.estImage ? Icons.image_rounded : Icons.picture_as_pdf_rounded, size: 18, color: p.texteDoux),
            label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 180), child: Text(x.nom, overflow: TextOverflow.ellipsis)),
            deleteButtonTooltipMessage: 'Retirer ${x.nom}',
            onPressed: () => _ouvrir(context, x),
            onDeleted: () async {
              final etat = PorteeEtat.lire(context);
              if (await confirmer(context, titre: 'Retirer ce fichier\u00A0?', texte: '${x.nom} sera effacé $deApp.', oui: 'Retirer', danger: true) && context.mounted) {
                await agir(context, () => etat.retirerPiece(x.id));
              }
            },
          ),
      ],
    );
  }

  Future<void> _ouvrir(BuildContext context, Piece x) async {
    final fichiers = Services.de(context).fichiers;
    final octets = await PorteeEtat.lire(context).contenu(x.id);
    if (octets == null || !context.mounted) return;
    if (x.estImage) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _Image(x, octets)));
    } else if (await confirmer(context,
        titre: 'Ouvrir ${x.nom}\u00A0?', texte: '$nomApp en garde une copie chiffrée. Pour le lire, enregistre-le dans tes fichiers\u00A0: cette copie-là ne sera pas protégée.', oui: 'Enregistrer')) {
      await fichiers.enregistrer(x.nom, octets);
    }
  }
}

class _Image extends StatelessWidget {
  const _Image(this.piece, this.octets);
  final Piece piece;
  final Uint8List octets;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(piece.nom, overflow: TextOverflow.ellipsis)),
        body: SafeArea(
          child: InteractiveViewer(
            maxScale: 6,
            child: Center(
              child: Image.memory(octets, semanticLabel: piece.nom, errorBuilder: (_, _, _) => const Text('Cette image ne se lit pas.')),
            ),
          ),
        ),
      );
}
