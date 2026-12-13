import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../game/models/bid.dart';
import '../game/models/game_config.dart';
import '../game/models/table_event.dart';
import '../game/state/game_controller.dart';
import '../l10n/generated/app_localizations.dart';
import '../salon/network_salon_session.dart';
import '../salon/screens/salon_screens.dart';
import '../screens/game/game_screen.dart';
import '../screens/game/widgets/peek_overlay.dart';
import '../screens/home/home_screen.dart';
import '../screens/rules/rules_screen.dart';
import '../screens/setup/setup_screen.dart';

/// Canvas commun au studio et aux tests de capture : 360 × 640 logiques,
/// rendus en 3× (1080 × 1920), avec une barre d'état factice 9:41.
const double screenshotWidth = 360;
const double screenshotHeight = 720;
const double screenshotPixelRatio = 3;
const double screenshotStatusBar = 24;

enum ScreenshotShot {
  home('Accueil', 'home'),
  salonHub('Salons multijoueurs', 'salonHub'),
  setup('Nouvelle partie', 'setup'),
  rules('Règles', 'rules'),
  tablePeek('Table — gobelet fermé', 'tablePeek'),
  tablePeekDice('Table — dés révélés', 'tablePeekDice'),
  tableBidding('Table — annonces', 'tableBidding'),
  tableReveal('Table — révélation', 'tableReveal');

  const ScreenshotShot(this.title, this.fileName);

  final String title;
  final String fileName;

  bool get needsGame => switch (this) {
        ScreenshotShot.tablePeek ||
        ScreenshotShot.tablePeekDice ||
        ScreenshotShot.tableBidding ||
        ScreenshotShot.tableReveal =>
          true,
        _ => false,
      };

  int get settleMs => switch (this) {
        ScreenshotShot.rules => 250,
        ScreenshotShot.tableReveal => 900,
        ScreenshotShot.tablePeekDice => 700,
        ScreenshotShot.tablePeek => 400,
        ScreenshotShot.tableBidding => 450,
        _ => 250,
      };
}

/// Construit le canvas complet pour une capture : MaterialApp locale,
/// MediaQuery fixe, barre d'état factice. `runKey` force une nouvelle
/// arborescence entre deux captures successives du même écran.
Widget buildScreenshotFrame({
  required ScreenshotShot shot,
  required String language,
  required Key boundaryKey,
  String runKey = '',
}) {
  return RepaintBoundary(
    key: boundaryKey,
    child: SizedBox(
      width: screenshotWidth,
      height: screenshotHeight,
      child: MaterialApp(
        key: ValueKey('$language-${shot.name}-$runKey'),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('fr')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          return MediaQuery(
            data: const MediaQueryData(
              size: Size(screenshotWidth, screenshotHeight),
              devicePixelRatio: screenshotPixelRatio,
              padding: EdgeInsets.only(top: screenshotStatusBar),
              viewPadding: EdgeInsets.only(top: screenshotStatusBar),
              textScaler: TextScaler.noScaling,
              platformBrightness: Brightness.dark,
              disableAnimations: true,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                child ?? const SizedBox.shrink(),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: screenshotStatusBar,
                  child: _FakeStatusBar(),
                ),
              ],
            ),
          );
        },
        home: buildScreenshotScene(shot, language),
      ),
    ),
  );
}

Widget buildScreenshotScene(ScreenshotShot shot, String language) {
  switch (shot) {
    case ScreenshotShot.home:
      return const HomeScreen();
    case ScreenshotShot.salonHub:
      final session = NetworkSalonSession();
      return _SessionHost(
        session: session,
        child: SalonHomeScreen(session: session),
      );
    case ScreenshotShot.setup:
      return const SetupScreen();
    case ScreenshotShot.rules:
      return const RulesScreen();
    case ScreenshotShot.tablePeek:
    case ScreenshotShot.tableBidding:
    case ScreenshotShot.tableReveal:
      return GameScreen(controller: buildScreenshotController(shot, language));
    case ScreenshotShot.tablePeekDice:
      final controller = buildScreenshotController(shot, language);
      final round = controller.round;
      final dice = controller.players[controller.humanSeat].dice;
      final palifico = controller.palifico;
      final starterName = controller.players.first.name;
      controller.dispose();
      return Scaffold(
        backgroundColor: AppColors.ink,
        body: PeekOverlay(
          round: round,
          dice: dice,
          palifico: palifico,
          humanStarts: true,
          starterName: starterName,
          canBeginBidding: true,
          onReady: () {},
          debugRevealed: true,
        ),
      );
  }
}

/// Table figée : graine fixe, bots à une heure, humain au siège 0. Les
/// annonces puis le Dudo sont joués pour produire les scènes.
GameController buildScreenshotController(
  ScreenshotShot shot,
  String language,
) {
  final controller = GameController(
    config: const GameConfig(
      opponentCount: 3,
      difficulty: BotDifficulty.flibustier,
      calzaEnabled: true,
      salsaEnabled: false,
      mysteryCupEnabled: false,
    ),
    humanSeat: 0,
    shuffleSeats: false,
    humanName: language == 'fr' ? 'Toi' : 'You',
    autoPlayBots: true,
    botDelay: const Duration(hours: 1),
    enforceTurnTimeout: false,
    roundSeeds: () => 20261212,
  );
  if (shot == ScreenshotShot.tablePeek ||
      shot == ScreenshotShot.tablePeekDice) {
    return controller;
  }
  controller.beginBidding();
  controller.submitHumanBid(
    const Bid(quantity: 3, face: 2, playerSeat: 0),
  );
  for (final raise in const [(4, 2), (5, 3), (6, 3)]) {
    if (controller.phase != GamePhase.bidding) break;
    controller.seatBid(
      controller.currentPlayer,
      Bid(
        quantity: raise.$1,
        face: raise.$2,
        playerSeat: controller.currentPlayer,
      ),
    );
  }
  if (shot == ScreenshotShot.tableReveal) {
    controller.callHumanDudo();
  }
  return controller;
}

class _SessionHost extends StatefulWidget {
  const _SessionHost({required this.session, required this.child});

  final NetworkSalonSession session;
  final Widget child;

  @override
  State<_SessionHost> createState() => _SessionHostState();
}

class _SessionHostState extends State<_SessionHost> {
  @override
  void dispose() {
    // La session démarre un watchdog périodique : sans dispose, le test
    // laisse un timer pendant.
    widget.session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _FakeStatusBar extends StatelessWidget {
  const _FakeStatusBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Text(
            '9:41',
            style: TextStyle(
              color: AppColors.parchment,
              fontSize: 12,
              fontFamily: 'AlegreyaSans',
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.none,
              decorationColor: Colors.transparent,
            ),
          ),
          const Spacer(),
          Icon(Icons.signal_cellular_alt,
              size: 12, color: AppColors.parchment),
          const SizedBox(width: 4),
          Icon(Icons.wifi, size: 12, color: AppColors.parchment),
          const SizedBox(width: 4),
          Icon(Icons.battery_full, size: 13, color: AppColors.parchment),
        ],
      ),
    );
  }
}
