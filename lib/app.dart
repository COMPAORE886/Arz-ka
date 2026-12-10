import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'composants/cauri.dart';
import 'domaine/modeles.dart';
import 'ecrans/bienvenue.dart';
import 'ecrans/coquille.dart';
import 'etat/boucle_etat.dart';
import 'theme/theme.dart';

class BoucleApp extends StatelessWidget {
  const BoucleApp({super.key, required this.etat});

  final BoucleEtat etat;

  @override
  Widget build(BuildContext context) {
    return PorteeBoucle(
      etat: etat,
      child: ListenableBuilder(
        listenable: etat,
        builder: (context, _) {
          final choix = etat.reglages?.theme ?? ChoixTheme.systeme;
          return MaterialApp(
            title: 'Boucle',
            debugShowCheckedModeBanner: false,
            locale: const Locale('fr'),
            supportedLocales: const [Locale('fr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: construireTheme(Palette.clair),
            darkTheme: construireTheme(Palette.nuit),
            themeMode: switch (choix) {
              ChoixTheme.clair => ThemeMode.light,
              ChoixTheme.sombre => ThemeMode.dark,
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
                child: enfant!,
              );
            },
            home: !etat.pret
                ? const _Ouverture()
                : etat.configure
                    ? const Coquille()
                    : const Bienvenue(),
          );
        },
      ),
    );
  }
}

class _Ouverture extends StatelessWidget {
  const _Ouverture();

  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Cauri(taille: 44)));
}
