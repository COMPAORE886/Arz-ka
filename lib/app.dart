import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'composants/formulaire.dart';
import 'composants/ouverture.dart';
import 'domaine/modeles.dart';
import 'domaine/nom.dart';
import 'donnees/fichiers.dart';
import 'donnees/nuage.dart';
import 'ecrans/bienvenue.dart';
import 'ecrans/coquille.dart';
import 'ecrans/secours.dart';
import 'ecrans/verrouillage.dart';
import 'etat/etat_app.dart';
import 'securite/verrou.dart';
import 'theme/theme.dart';

class Application extends StatefulWidget {
  const Application({super.key, required this.etat, required this.verrou, required this.fichiers, this.copie});

  final EtatApp etat;
  final Verrou verrou;
  final Fichiers fichiers;
  final CopieChiffree? copie;

  @override
  State<Application> createState() => _ApplicationState();
}

/// S'inscrit auprès du système avant l'application elle-même : quand Arzèka est fermée à clé,
/// le bouton « Retour » ne doit rien dépiler derrière l'écran du code.
class _ApplicationState extends State<Application> with WidgetsBindingObserver {
  final _navigateur = GlobalKey<NavigatorState>();
  final _navigateurDuVerrou = GlobalKey<NavigatorState>();

  /// L'animation d'entrée, au premier lancement seulement : revenir dans Arzèka ne la rejoue pas.
  bool _ouverture = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.etat.alerte.addListener(_montrerAlerte);
  }

  @override
  void dispose() {
    widget.etat.alerte.removeListener(_montrerAlerte);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _montrerAlerte() {
    final message = widget.etat.alerte.value;
    final context = _navigateur.currentState?.overlay?.context;
    if (message == null || context == null) return;
    widget.etat.alerte.value = null;
    unawaited(dire(context, message, titre: 'Pas enregistré'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
        widget.verrou.voiler();
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        widget.verrou.sortir();
        widget.etat.montrer(false);
        // En quittant l'application, la copie chiffrée se met à jour si quelque chose a changé.
        if (state == AppLifecycleState.paused) unawaited(widget.copie?.copier(widget.etat));
      case AppLifecycleState.resumed:
        widget.verrou.revenir();
        widget.etat.reveiller();
      case AppLifecycleState.detached:
    }
  }

  @override
  Future<bool> didPopRoute() async {
    if (!widget.verrou.ferme) return false;
    final nav = _navigateurDuVerrou.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else {
      await SystemNavigator.pop();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final etat = widget.etat;
    return PorteeEtat(
      etat: etat,
      child: Services(
        verrou: widget.verrou,
        fichiers: widget.fichiers,
        copie: widget.copie,
        child: ListenableBuilder(
          listenable: etat,
          builder: (context, _) {
            final choix = etat.reglages?.theme ?? ChoixTheme.systeme;
            return MaterialApp(
              title: nomApp,
              navigatorKey: _navigateur,
              debugShowCheckedModeBanner: false,
              locale: const Locale('fr'),
              supportedLocales: const [Locale('fr')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: construireTheme(Palette.clair),
              darkTheme: construireTheme(choix == ChoixTheme.noir ? Palette.noir : Palette.nuit),
              themeMode: switch (choix) {
                ChoixTheme.clair => ThemeMode.light,
                ChoixTheme.sombre || ChoixTheme.noir => ThemeMode.dark,
                ChoixTheme.systeme => ThemeMode.system,
              },
              builder: (context, enfant) {
                final sombre = Theme.of(context).brightness == Brightness.dark;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: (sombre ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarContrastEnforced: false,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _SousVerrou(verrou: widget.verrou, navigateur: _navigateurDuVerrou, enfant: enfant!),
                      if (_ouverture) Ouverture(prete: etat.pret || etat.panne != null, surFin: () => setState(() => _ouverture = false)),
                    ],
                  ),
                );
              },
              home: etat.panne != null
                  ? const EcranSecours()
                  : !etat.pret
                      ? const Voile()
                      : etat.configure
                          ? Coquille(key: ValueKey(etat.enVisite))
                          : const Bienvenue(),
            );
          },
        ),
      ),
    );
  }
}

/// Fermée à clé, l'application garde sa place mais ne se dessine plus, ne se lit plus et ne se touche plus.
class _SousVerrou extends StatelessWidget {
  const _SousVerrou({required this.verrou, required this.navigateur, required this.enfant});

  final Verrou verrou;
  final GlobalKey<NavigatorState> navigateur;
  final Widget enfant;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: verrou,
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: [
            Offstage(offstage: verrou.ferme, child: ExcludeFocus(excluding: verrou.ferme, child: TickerMode(enabled: !verrou.ferme, child: enfant))),
            if (verrou.ferme)
              // Son propre navigateur : ses fenêtres de confirmation restent au-dessus de l'application fermée.
              HeroControllerScope.none(
                child: Navigator(key: navigateur, onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => EcranVerrou(verrou: verrou))),
              ),
            if (verrou.couvert) const Voile(),
          ],
        ),
      );
}
