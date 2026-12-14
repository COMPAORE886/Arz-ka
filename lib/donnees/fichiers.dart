/// Choisir un fichier du téléphone ou en enregistrer un, par la fenêtre du système : aucune permission à demander.
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';

import '../etat/etat_app.dart';
import '../securite/verrou.dart';
import 'nuage.dart';

const typesMime = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'pdf': 'application/pdf',
  'csv': 'text/csv',
  'json': 'application/json',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'arzeka': 'application/octet-stream',
};

abstract class Fichiers {
  /// Null si la personne a renoncé.
  Future<FichierJoint?> choisir({List<String>? extensions});

  /// Faux si la personne a renoncé.
  Future<bool> enregistrer(String nom, Uint8List octets);
}

class FichiersTelephone implements Fichiers {
  const FichiersTelephone(this._verrou);
  final Verrou _verrou;

  @override
  Future<FichierJoint?> choisir({List<String>? extensions}) async {
    final f = await _verrou.enChoisissant(() => FilePicker.pickFile(type: extensions == null ? FileType.any : FileType.custom, allowedExtensions: extensions));
    if (f == null) return null;
    final octets = await f.readAsBytes();
    // Android laisse une copie en clair dans le cache : on ne la garde pas.
    try {
      await FilePicker.clearTemporaryFiles();
    } on Object {
      // Rien à nettoyer sur cette plateforme.
    }
    return FichierJoint(f.name, typesMime[f.extension?.toLowerCase()] ?? 'application/octet-stream', octets);
  }

  @override
  Future<bool> enregistrer(String nom, Uint8List octets) async =>
      await _verrou.enChoisissant(() => FilePicker.saveFile(fileName: nom, bytes: octets, mimeType: typesMime[nom.split('.').last] ?? 'application/octet-stream')) != null;
}

/// Ce que l'application demande au téléphone : son verrou, ses fichiers et, sur Android, la copie chiffrée.
class Services extends InheritedWidget {
  const Services({super.key, required this.verrou, required this.fichiers, this.copie, required super.child});

  final Verrou verrou;
  final Fichiers fichiers;

  /// Null là où la copie automatique n'existe pas (iPhone, web).
  final CopieChiffree? copie;

  static Services de(BuildContext context) => context.getInheritedWidgetOfExactType<Services>()!;

  @override
  bool updateShouldNotify(Services ancien) => false;
}

const tailleMaxPiece = 5 * 1024 * 1024;

/// Un reçu ou un bulletin, en image ou en PDF, de taille raisonnable.
Future<FichierJoint?> choisirPiece(BuildContext context) async {
  final f = await Services.de(context).fichiers.choisir(extensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf']);
  if (f != null && f.octets.length > tailleMaxPiece) {
    throw const Refus('Ce fichier est trop lourd. Choisis une image ou un PDF de moins de 5 Mo.');
  }
  return f;
}
