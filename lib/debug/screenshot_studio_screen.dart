import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:share_plus/share_plus.dart';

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
import 'screenshot_zip.dart';

/// Studio de captures (DEBUG) : rend les vrais écrans Android dans un
/// canvas 1080 × 1920 (360 × 640 en 3×), en français et en anglais,
/// puis exporte un ZIP partageable. Aucun émulateur : tout se passe sur
/// l'appareil. Même principe que le studio iOS.
class ScreenshotStudioScreen extends StatefulWidget {
  const ScreenshotStudioScreen({super.key});

  @override
  State<ScreenshotStudioScreen> createState() => _ScreenshotStudioScreenState();
}

class _ScreenshotStudioScreenState extends State<ScreenshotStudioScreen> {
  static const double _width = 360;
  static const double _height = 640;
  static const double _pixelRatio = 3;
  static const double _statusBar = 24;

  /// Mode automatique (CI/émulateur) : ouvrir directement le studio dans
  /// une build `--dart-define=DUDO_CAPTURE=true`, générer, sans feuille de
  /// partage. Le ZIP reste dans le cache de l'app.
  static const bool _auto = bool.fromEnvironment('DUDO_CAPTURE');

  final Set<String> _languages = {'fr', 'en'};
  final Set<_Shot> _shots = _Shot.values.toSet();

  bool _generating = false;
  String _progress = '';
  String? _error;
  Widget? _preview;
  GlobalKey _boundaryKey = GlobalKey();
  int _run = 0;

  bool get _canGenerate =>
      !_generating && _languages.isNotEmpty && _shots.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _generate(share: false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.parchment,
        title: const Text('Studio de captures'),
      ),
      body: _generating
          ? _generatingBody()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Text(
                  'Rend les écrans réels en 1080 × 1920 (3×), en FR et EN, '
                  'puis partage un ZIP. Page de debug uniquement.',
                  style: TextStyle(color: AppColors.parchmentMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                _section('Langues'),
                for (final code in const ['fr', 'en'])
                  SwitchListTile(
                    value: _languages.contains(code),
                    title: Text(code == 'fr' ? 'Français' : 'English'),
                    onChanged: (on) => setState(() {
                      on ? _languages.add(code) : _languages.remove(code);
                    }),
                  ),
                _section('Écrans'),
                for (final shot in _Shot.values)
                  SwitchListTile(
                    value: _shots.contains(shot),
                    title: Text(shot.title),
                    onChanged: (on) => setState(() {
                      on ? _shots.add(shot) : _shots.remove(shot);
                    }),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _canGenerate ? _generate : null,
                  child: const Text('Générer les captures'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: AppColors.blood, fontSize: 12),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _generatingBody() {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_preview != null)
          Center(
            child: FittedBox(
              child: _preview!,
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 24,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _progress,
                style: TextStyle(
                  color: AppColors.parchment,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: AppColors.brassDim,
          fontSize: 11,
          letterSpacing: 2,
        ),
      ),
    );
  }

  // MARK: - Génération

  Future<void> _generate({bool share = true}) async {
    setState(() {
      _generating = true;
      _error = null;
      _progress = '';
    });
    final entries = <MapEntry<String, Uint8List>>[];
    try {
      final languages = const ['fr', 'en'].where(_languages.contains);
      final shots = _Shot.values.where(_shots.contains);
      final total = languages.length * shots.length;
      var done = 0;

      for (final language in languages) {
        for (final shot in shots) {
          done++;
          final key = GlobalKey();
          _run++;
          setState(() {
            _progress = '$language · ${shot.fileName} · $done/$total';
            _boundaryKey = key;
            _preview = _frame(shot, language, key);
          });
          await WidgetsBinding.instance.endOfFrame;
          await Future<void>.delayed(Duration(milliseconds: shot.settleMs));
          await WidgetsBinding.instance.endOfFrame;

          final bytes = await _capture();
          entries.add(MapEntry('$language/${shot.fileName}.png', bytes));
        }
      }

      final zip = ScreenshotZip.make(entries);
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '')
          .replaceAll('-', '')
          .split('.')
          .first;
      final file = File('${Directory.systemTemp.path}/dudo-captures-$stamp.zip');
      await file.writeAsBytes(zip, flush: true);
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: 'Captures Dudo (${entries.length})',
          ),
        );
      } else {
        _progress = 'ZIP : ${file.path}';
      }
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
          _preview = null;
          _progress = '';
        });
      }
    }
  }

  Future<Uint8List> _capture() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) throw StateError('Aperçu non rendu.');
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw StateError('PNG vide.');
    return data.buffer.asUint8List();
  }

  Widget _frame(_Shot shot, String language, GlobalKey key) {
    final controller = shot.needsGame ? _controller(shot, language) : null;
    final body = _scene(shot, language, controller);
    return RepaintBoundary(
      key: key,
      child: SizedBox(
        width: _width,
        height: _height,
        child: MaterialApp(
          key: ValueKey('$language-${shot.name}-$_run'),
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
                size: Size(_width, _height),
                devicePixelRatio: _pixelRatio,
                padding: EdgeInsets.only(top: _statusBar),
                viewPadding: EdgeInsets.only(top: _statusBar),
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
                    height: _statusBar,
                    child: _FakeStatusBar(),
                  ),
                ],
              ),
            );
          },
          home: body,
        ),
      ),
    );
  }

  Widget _scene(_Shot shot, String language, GameController? controller) {
    switch (shot) {
      case _Shot.home:
        return const HomeScreen();
      case _Shot.salonHub:
        return SalonHomeScreen(session: NetworkSalonSession());
      case _Shot.setup:
        return const SetupScreen();
      case _Shot.rules:
        return const RulesScreen();
      case _Shot.tablePeek:
        return GameScreen(controller: controller);
      case _Shot.tablePeekDice:
        return Scaffold(
          backgroundColor: AppColors.ink,
          body: PeekOverlay(
            round: controller!.round,
            dice: controller.players[controller.humanSeat].dice,
            palifico: controller.palifico,
            humanStarts: true,
            starterName: controller.players.first.name,
            canBeginBidding: true,
            onReady: () {},
            debugRevealed: true,
          ),
        );
      case _Shot.tableBidding:
        return GameScreen(controller: controller);
      case _Shot.tableReveal:
        return GameScreen(controller: controller);
    }
  }

  /// Table figée : graine fixe, bots à une heure, humain au siège 0.
  GameController _controller(_Shot shot, String language) {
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
    if (shot == _Shot.tablePeek || shot == _Shot.tablePeekDice) {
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
        Bid(quantity: raise.$1, face: raise.$2, playerSeat: controller.currentPlayer),
      );
    }
    if (shot == _Shot.tableReveal) {
      controller.callHumanDudo();
    }
    return controller;
  }
}

// MARK: - écrans

enum _Shot {
  home('Accueil', 'home'),
  salonHub('Salons multijoueurs', 'salonHub'),
  setup('Nouvelle partie', 'setup'),
  rules('Règles', 'rules'),
  tablePeek('Table — gobelet fermé', 'tablePeek'),
  tablePeekDice('Table — dés révélés', 'tablePeekDice'),
  tableBidding('Table — annonces', 'tableBidding'),
  tableReveal('Table — révélation', 'tableReveal');

  const _Shot(this.title, this.fileName);

  final String title;
  final String fileName;

  bool get needsGame => switch (this) {
        _Shot.tablePeek ||
        _Shot.tablePeekDice ||
        _Shot.tableBidding ||
        _Shot.tableReveal =>
          true,
        _ => false,
      };

  int get settleMs => switch (this) {
        _Shot.rules => 250,
        _Shot.tableReveal => 900,
        _Shot.tablePeekDice => 700,
        _Shot.tablePeek => 400,
        _Shot.tableBidding => 450,
        _ => 250,
      };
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
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Icon(Icons.signal_cellular_alt, size: 12, color: AppColors.parchment),
          const SizedBox(width: 4),
          Icon(Icons.wifi, size: 12, color: AppColors.parchment),
          const SizedBox(width: 4),
          Icon(Icons.battery_full, size: 13, color: AppColors.parchment),
        ],
      ),
    );
  }
}
