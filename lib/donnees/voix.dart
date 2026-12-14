/// Le micro, par la reconnaissance vocale d'Android (voir MainActivity.kt). Arzèka ne reçoit que le texte entendu ;
/// elle ne garde ni n'envoie aucun son. Sur iPhone et sur le web, on dicte avec le micro du clavier.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ce que le téléphone sait faire.
class EtatVoix {
  const EtatVoix({required this.surAppareil, required this.systeme});

  /// Une reconnaissance qui reste dans le téléphone (Android 12 et plus, si le fabricant l'a installée).
  final bool surAppareil;

  /// Le service vocal du téléphone, qui peut passer par Internet selon l'application qui le fournit.
  final bool systeme;

  bool get rien => !surAppareil && !systeme;
}

sealed class EvenementVoix {
  const EvenementVoix();
}

/// La force de la voix, de 0 à 1.
class Niveau extends EvenementVoix {
  const Niveau(this.valeur);
  final double valeur;
}

/// Ce qui est entendu jusqu'ici, encore provisoire.
class Partiel extends EvenementVoix {
  const Partiel(this.texte);
  final String texte;
}

class Entendu extends EvenementVoix {
  const Entendu(this.texte);
  final String texte;
}

class ErreurVoix extends EvenementVoix {
  const ErreurVoix(this.code);
  final int code;

  /// Les codes de SpeechRecognizer, dits simplement.
  String get message => switch (code) {
        6 => 'Je n’ai rien entendu. Approche le téléphone et recommence.',
        7 => 'Je n’ai pas compris. Recommence, ou écris-le.',
        8 => 'Le micro est déjà pris par une autre application.',
        9 => 'Arzèka n’a pas le droit d’utiliser le micro. Tu peux le lui donner dans les réglages du téléphone.',
        12 || 13 => 'Le français n’est pas installé pour l’écoute hors connexion sur ce téléphone.',
        1 || 2 || 4 || 11 => 'Le service vocal du téléphone n’a pas pu répondre.',
        3 => 'Le micro ne répond pas.',
        _ => 'L’écoute s’est arrêtée (code $code). Tu peux l’écrire à la place.',
      };

  /// Sans le français hors connexion, la personne peut encore choisir le service du téléphone.
  bool get langueAbsente => code == 12 || code == 13;
}

/// Le micro a fini d'écouter.
class FinVoix extends EvenementVoix {
  const FinVoix();
}

abstract final class Voix {
  static const _methodes = MethodChannel('app/voix');
  static const _evenements = EventChannel('app/voix/evenements');

  /// Pour les tests : faire comme si l'on était sur Android.
  @visibleForTesting
  static bool? android;

  static bool get _android => android ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  /// Null quand le micro ne passe pas par Arzèka : on dicte alors avec le clavier.
  static Future<EtatVoix?> etat() async {
    if (!_android) return null;
    try {
      final r = await _methodes.invokeMapMethod<String, Object?>('etat');
      if (r == null) return null;
      return EtatVoix(surAppareil: r['surAppareil'] == true, systeme: r['systeme'] == true);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Stream<EvenementVoix> evenements() => _evenements.receiveBroadcastStream().map((e) {
        final m = (e as Map).cast<String, Object?>();
        return switch (m['type']) {
          'niveau' => Niveau((((m['valeur'] as num?) ?? -2) + 2).clamp(0, 12) / 12),
          'partiel' => Partiel(m['texte'] as String? ?? ''),
          'final' => Entendu(m['texte'] as String? ?? ''),
          'erreur' => ErreurVoix(m['code'] as int? ?? 0),
          _ => const FinVoix(),
        };
      });

  /// « ecoute » si le micro est ouvert ; sinon la raison : « permission-refusee », « pas-sur-appareil », « indisponible ».
  static Future<String> ecouter({required bool surAppareil}) async =>
      await _methodes.invokeMethod<String>('ecouter', {'surAppareil': surAppareil}) ?? 'indisponible';

  /// Termine l'écoute ; le texte entendu arrive encore.
  static Future<void> arreter() => _methodes.invokeMethod<void>('arreter');

  /// Abandonne l'écoute, sans résultat.
  static Future<void> annuler() async {
    if (!_android) return;
    try {
      await _methodes.invokeMethod<void>('annuler');
    } on MissingPluginException {
      // Rien n'écoutait.
    }
  }
}
