/// Retrouver des opérations : mots, période, type, compte, calebasse.
library;

import 'modeles.dart';
import 'regles.dart';

/// Minuscules et sans accents : « electricite » trouve « Électricité ».
String plat(String s) {
  const avec = 'àâäáãéèêëíìîïóòôöõúùûüçñ’', sans = "aaaaaeeeeiiiiooooouuuucn'";
  final bas = s.toLowerCase();
  StringBuffer? b;
  for (var i = 0; i < bas.length; i++) {
    final c = bas.codeUnitAt(i);
    // La plupart des lettres n'ont pas d'accent : rien à chercher, et rien à recopier tant qu'aucune n'en a.
    if (c < 128) {
      b?.writeCharCode(c);
      continue;
    }
    b ??= StringBuffer(bas.substring(0, i));
    final k = avec.indexOf(bas[i]);
    b.write(k < 0 ? bas[i] : sans[k]);
  }
  return b == null ? bas : b.toString().replaceAll('œ', 'oe');
}

/// Ce texte, déjà mis à plat, cite-t-il ce nom en entier ? Un « s » de plus ne change rien.
bool cite(String texte, String nom) {
  final n = plat(nom).trim();
  return n.length >= 3 && RegExp('(^|[^a-z0-9])${RegExp.escape(n)}s?(\$|[^a-z0-9])').hasMatch(texte);
}

/// Le sous-point que désigne une note : celui de la dernière dépense écrite pareil, sinon celui qu'elle nomme.
SousPoint? sousPointDevine(Donnees d, String? calebasseId, String note) {
  final livre = Livre.de(d), points = livre.sousPointsDe(calebasseId), t = plat(note).trim();
  if (points.isEmpty || t.isEmpty) return null;
  final pareille = d.operations.where((o) => o.calebasseId == calebasseId && o.sousPointId != null && plat(o.note).trim() == t).firstOrNull;
  return points.where((x) => x.id == pareille?.sousPointId).firstOrNull ?? points.where((x) => cite(t, x.nom)).firstOrNull;
}

class Filtre {
  const Filtre({this.texte = '', this.types = const {}, this.compteId, this.calebasseId, this.sousPointId, this.debut, this.fin});

  final String texte;
  final Set<TypeOperation> types;
  final String? compteId;
  final String? calebasseId;
  final String? sousPointId;

  /// Du jour [debut] compris au jour [fin] non compris.
  final DateTime? debut;
  final DateTime? fin;

  int get nombre => (types.isEmpty ? 0 : 1) + (compteId == null ? 0 : 1) + (calebasseId == null ? 0 : 1);

  Filtre copyWith({
    String? texte,
    Set<TypeOperation>? types,
    String? Function()? compteId,
    String? Function()? calebasseId,
    String? Function()? sousPointId,
    DateTime? Function()? debut,
    DateTime? Function()? fin,
  }) =>
      Filtre(
        texte: texte ?? this.texte,
        types: types ?? this.types,
        compteId: compteId == null ? this.compteId : compteId(),
        calebasseId: calebasseId == null ? this.calebasseId : calebasseId(),
        // Changer de calebasse oublie le sous-point de l'ancienne.
        sousPointId: sousPointId != null ? sousPointId() : (calebasseId == null ? this.sousPointId : null),
        debut: debut == null ? this.debut : debut(),
        fin: fin == null ? this.fin : fin(),
      );

  @override
  bool operator ==(Object other) =>
      other is Filtre &&
      other.texte == texte &&
      other.types.length == types.length &&
      other.types.containsAll(types) &&
      other.compteId == compteId &&
      other.calebasseId == calebasseId &&
      other.sousPointId == sousPointId &&
      other.debut == debut &&
      other.fin == fin;

  @override
  int get hashCode => Object.hash(texte, types.length, compteId, calebasseId, sousPointId, debut, fin);
}

/// Chaque mot cherché doit se trouver dans la note, la calebasse, le sous-point, le compte, le type ou le montant.
List<Operation> filtrer(Donnees d, Filtre f) {
  final livre = Livre.de(d);
  final mots = plat(f.texte).split(RegExp(r'\s+')).where((m) => m.isNotEmpty).toList();
  // Un montant tapé « 2 500 » se cherche aussi sans espace.
  final chiffres = RegExp(r'^[\d\s]+$').hasMatch(f.texte.trim()) ? f.texte.replaceAll(RegExp(r'\s'), '') : null;
  final noms = {for (final c in d.calebasses) c.id: plat(c.nom), for (final x in d.sousPoints) x.id: plat(x.nom), for (final c in d.comptes) c.id: plat(c.nom)};
  final types = {for (final t in TypeOperation.values) t: plat(t.libelle)};
  final source = f.debut == null && f.fin == null ? d.operations : livre.entre(f.debut ?? DateTime(1900), f.fin ?? DateTime(9999));
  return [
    for (final o in source)
      if ((f.types.isEmpty || f.types.contains(o.type)) &&
          (f.compteId == null || o.compteId == f.compteId || o.versCompteId == f.compteId) &&
          (f.calebasseId == null || o.calebasseId == f.calebasseId || o.parts.containsKey(f.calebasseId)) &&
          (f.sousPointId == null || o.sousPointId == f.sousPointId) &&
          (chiffres != null
              ? o.montant.toString().startsWith(chiffres) || o.note.contains(f.texte.trim())
              : mots.every((m) {
                  if (plat(o.note).contains(m) || types[o.type]!.contains(m)) return true;
                  return [o.calebasseId, o.sousPointId, o.compteId, o.versCompteId, ...o.parts.keys].any((id) => noms[id]?.contains(m) ?? false);
                })))
        o,
  ];
}
