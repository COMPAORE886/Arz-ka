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

class Filtre {
  const Filtre({this.texte = '', this.types = const {}, this.compteId, this.calebasseId, this.debut, this.fin});

  final String texte;
  final Set<TypeOperation> types;
  final String? compteId;
  final String? calebasseId;

  /// Du jour [debut] compris au jour [fin] non compris.
  final DateTime? debut;
  final DateTime? fin;

  int get nombre => (types.isEmpty ? 0 : 1) + (compteId == null ? 0 : 1) + (calebasseId == null ? 0 : 1);

  Filtre copyWith({String? texte, Set<TypeOperation>? types, String? Function()? compteId, String? Function()? calebasseId, DateTime? Function()? debut, DateTime? Function()? fin}) => Filtre(
        texte: texte ?? this.texte,
        types: types ?? this.types,
        compteId: compteId == null ? this.compteId : compteId(),
        calebasseId: calebasseId == null ? this.calebasseId : calebasseId(),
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
      other.debut == debut &&
      other.fin == fin;

  @override
  int get hashCode => Object.hash(texte, types.length, compteId, calebasseId, debut, fin);
}

/// Chaque mot cherché doit se trouver dans la note, la calebasse, le compte, le type ou le montant.
List<Operation> filtrer(Donnees d, Filtre f) {
  final livre = Livre.de(d);
  final mots = plat(f.texte).split(RegExp(r'\s+')).where((m) => m.isNotEmpty).toList();
  // Un montant tapé « 2 500 » se cherche aussi sans espace.
  final chiffres = RegExp(r'^[\d\s]+$').hasMatch(f.texte.trim()) ? f.texte.replaceAll(RegExp(r'\s'), '') : null;
  final noms = {for (final c in d.calebasses) c.id: plat(c.nom), for (final c in d.comptes) c.id: plat(c.nom)};
  final types = {for (final t in TypeOperation.values) t: plat(t.libelle)};
  final source = f.debut == null && f.fin == null ? d.operations : livre.entre(f.debut ?? DateTime(1900), f.fin ?? DateTime(9999));
  return [
    for (final o in source)
      if ((f.types.isEmpty || f.types.contains(o.type)) &&
          (f.compteId == null || o.compteId == f.compteId || o.versCompteId == f.compteId) &&
          (f.calebasseId == null || o.calebasseId == f.calebasseId || o.parts.containsKey(f.calebasseId)) &&
          (chiffres != null
              ? o.montant.toString().startsWith(chiffres) || o.note.contains(f.texte.trim())
              : mots.every((m) {
                  if (plat(o.note).contains(m) || types[o.type]!.contains(m)) return true;
                  return [o.calebasseId, o.compteId, o.versCompteId, ...o.parts.keys].any((id) => noms[id]?.contains(m) ?? false);
                })))
        o,
  ];
}
