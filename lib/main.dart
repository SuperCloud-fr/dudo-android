import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/deep_links.dart';
import 'core/navigation.dart';
import 'core/player_name.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_palette.dart';
import 'salon/blocked_players.dart';
import 'salon/network_salon_session.dart';
import 'salon/screens/salon_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PaletteStore.restore();
  await BlockedPlayers.instance.restore();
  await PlayerNameStore.restore();
  void applySystemChrome() {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.ink,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }

  applySystemChrome();
  // A palette swap must re-ink the system chrome as well.
  PaletteStore.notifier.addListener(applySystemChrome);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const DudoApp());
  _installDeepLinks();
}

/// Un lien `dudo://join/CODE` (ou le lien web `/join/CODE`) ouvre le flux
/// « Rejoindre » avec le code prérempli, par-dessus l'accueil des salons.
void _installDeepLinks() {
  DeepLinks.listen(_openSalonLink);
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final code = await DeepLinks.initialCode();
    if (code != null) _openSalonLink(code);
  });
}

void _openSalonLink(String code) {
  final navigator = dudoNavigatorKey.currentState;
  if (navigator == null) return;
  // Un lien reçu en pleine partie ne doit pas empiler un second salon :
  // on revient d'abord à l'accueil, puis on ouvre « Rejoindre ».
  navigator.popUntil((route) => route.isFirst);
  final session = NetworkSalonSession();
  navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => SalonHomeScreen(session: session),
    ),
  );
  navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => JoinSalonScreen(
        session: session,
        initialCode: code,
      ),
    ),
  );
}
