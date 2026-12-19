import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/player_name.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/ornaments.dart';
import '../../core/widgets/tavern_background.dart';
import '../../core/widgets/tavern_button.dart';
import '../../game/models/game_config.dart';
import '../../game/widgets/bot_difficulty_option.dart';
import '../../game/widgets/rule_toggle_card.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../screens/game/game_screen.dart';
import '../network_game.dart';
import '../network_salon_session.dart';
import '../blocked_players.dart';
import '../salon_models.dart';
import '../widgets/message_actions.dart';
import '../widgets/reaction_bar.dart';
import '../widgets/salon_bits.dart';
import '../widgets/salon_crew_card.dart';
import '../widgets/salon_message_bubble.dart';

/// "Créer un salon" / "Rejoindre un salon" and the lobby with code sharing,
/// IA adjustment, live reactions and chat. Works with any [SalonSession]
/// implementation (local prototype or network backend).
class SalonHomeScreen extends StatelessWidget {
  const SalonHomeScreen({super.key, required this.session});

  final SalonSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: TavernBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Center(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        RoundIconButton(
                          icon: Icons.arrow_back,
                          semanticLabel: l10n.salonBackToTavern,
                          onPressed: () => Navigator.of(context).pop(),
                          size: 42,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.salonHeader,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: AppColors.brass,
                                  letterSpacing: 2.2,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SalonTitle(l10n.salonHomeTitle),
                    const SizedBox(height: 6),
                    SalonHint(l10n.salonHomeHint),
                    const SizedBox(height: 24),
                    TavernButton(
                      label: l10n.salonCreateCta,
                      icon: Icons.wine_bar,
                      expand: true,
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CreateSalonScreen(session: session),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    TavernButton(
                      label: l10n.salonJoinCta,
                      icon: Icons.door_sliding_outlined,
                      tone: TavernButtonTone.ghost,
                      expand: true,
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => JoinSalonScreen(session: session),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    OrnamentDivider(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CreateSalonScreen extends StatefulWidget {
  const CreateSalonScreen({super.key, required this.session});

  final SalonSession session;

  @override
  State<CreateSalonScreen> createState() => _CreateSalonScreenState();
}

class _CreateSalonScreenState extends State<CreateSalonScreen> {
  late final TextEditingController _name;
  int _bots = 3;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: PlayerNameStore.name.isEmpty
          ? widget.session.myName
          : PlayerNameStore.name,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: TavernBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Center(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        RoundIconButton(
                          icon: Icons.arrow_back,
                          semanticLabel: l10n.salonBack,
                          onPressed: () => Navigator.of(context).pop(),
                          size: 42,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.salonCreateHeader,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: AppColors.brass,
                                  letterSpacing: 2.2,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SalonTitle(l10n.salonCreateTitle),
                    const SizedBox(height: 6),
                    SalonHint(l10n.salonCreateHint),
                    const SizedBox(height: 18),
                    SalonTextField(
                      label: l10n.salonNameLabel,
                      controller: _name,
                      maxLength: 14,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                    SalonSectionLabel(l10n.salonBotsSection),
                    const SizedBox(height: 8),
                    SalonCrewCard(
                      bots: _bots,
                      onMinus: () =>
                          setState(() => _bots = (_bots - 1).clamp(0, 5)),
                      onPlus: () =>
                          setState(() => _bots = (_bots + 1).clamp(0, 5)),
                    ),
                    const SizedBox(height: 22),
                    TavernButton(
                      label: l10n.salonCreateSubmit,
                      icon: Icons.record_voice_over_outlined,
                      expand: true,
                      onPressed: () async {
                        final name = _name.text.trim().isEmpty
                            ? l10n.salonDefaultName
                            : _name.text.trim();
                        await PlayerNameStore.save(name);
                        await widget.session.createSalon(name, _bots);
                        if (!context.mounted) return;
                        if (widget.session.code.isEmpty ||
                            widget.session.players.isEmpty) {
                          final last = widget.session.messages.isEmpty
                              ? l10n.salonCreateFailed
                              : widget.session.messages.last.body;
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(last)));
                          return;
                        }
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SalonLobbyScreen(session: widget.session),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class JoinSalonScreen extends StatefulWidget {
  const JoinSalonScreen({
    super.key,
    required this.session,
    this.initialCode,
  });

  final SalonSession session;

  /// Code prérempli par un lien d'invitation (`dudo://join/CODE`).
  final String? initialCode;

  @override
  State<JoinSalonScreen> createState() => _JoinSalonScreenState();
}

class _JoinSalonScreenState extends State<JoinSalonScreen> {
  late final TextEditingController _code;
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _code = TextEditingController(text: widget.initialCode ?? '');
    _name = TextEditingController(
      text: PlayerNameStore.name.isEmpty ? 'Mousse' : PlayerNameStore.name,
    );
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _canJoin => _code.text.length == 6 && _name.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: TavernBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Center(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        RoundIconButton(
                          icon: Icons.arrow_back,
                          semanticLabel: l10n.salonBack,
                          onPressed: () => Navigator.of(context).pop(),
                          size: 42,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.salonJoinHeader,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: AppColors.brass,
                                  letterSpacing: 2.2,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SalonTitle(l10n.salonJoinTitle),
                    const SizedBox(height: 6),
                    SalonHint(l10n.salonJoinHint),
                    const SizedBox(height: 18),
                    SalonTextField(
                      label: l10n.salonCodeLabel,
                      controller: _code,
                      maxLength: 6,
                      autofocus: widget.initialCode == null,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[A-HJ-NP-Z2-9]'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.cached, size: 16),
                        label: Text(l10n.salonPasteHint),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SalonTextField(
                      label: l10n.salonJoinNameLabel,
                      controller: _name,
                      maxLength: 14,
                      autofocus: widget.initialCode != null,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 22),
                    ListenableBuilder(
                      listenable: _code,
                      builder: (context, _) {
                        return TavernButton(
                          label: l10n.salonJoinSubmit,
                          icon: Icons.group_add_outlined,
                          expand: true,
                          onPressed: _canJoin
                              ? () async {
                                  await PlayerNameStore.save(_name.text.trim());
                                  final result = await widget.session.joinSalon(
                                    _code.text,
                                    _name.text.trim(),
                                  );
                                  if (context.mounted && !result.ok) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          result.message ??
                                              l10n.salonJoinFailed,
                                        ),
                                      ),
                                    );
                                  }
                                  if (context.mounted && result.ok) {
                                    Navigator.of(context).pushReplacement(
                                      MaterialPageRoute<void>(
                                        builder: (_) => SalonLobbyScreen(
                                          session: widget.session,
                                        ),
                                      ),
                                    );
                                  }
                                }
                              : null,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SalonLobbyScreen extends StatefulWidget {
  const SalonLobbyScreen({super.key, required this.session});

  final SalonSession session;

  @override
  State<SalonLobbyScreen> createState() => _SalonLobbyScreenState();
}

class _SalonLobbyScreenState extends State<SalonLobbyScreen> {
  bool _tableOpened = false;
  bool _starting = false;
  BotDifficulty _botDifficulty = BotDifficulty.flibustier;
  bool _salsa = false;
  bool _mysteryCup = false;
  Timer? _hostGoneNotice;
  Timer? _hostGoneFold;
  bool _hostGoneNoticeShown = false;

  /// The engine lives on the host's phone: a vanished host freezes every
  /// mirror. Guests get a clear message after a short silence, then another
  /// grace delay to let a dozed host come back before the table folds.
  static const Duration hostGoneNoticeDelay = Duration(seconds: 3);
  static const Duration hostGoneFoldDelay = Duration(seconds: 12);

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_refresh);
    // The salon frame of a mid-game arrival is processed BEFORE this
    // screen exists (the join handshake completes first), so no later
    // notify may ever come — a quiet game pushes nothing. The hop-to-
    // table check then waited for ANY session notification: in the
    // field, the arriving sailor had to send a CHAT message to finally
    // reach the table. Evaluate once at mount, whatever the traffic.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _hostGoneNotice?.cancel();
    _hostGoneFold?.cancel();
    widget.session.removeListener(_refresh);
    super.dispose();
  }

  /// Folds the table route back to the lobby while the host is away.
  void _foldHostGoneTable() {
    _hostGoneFold = null;
    _hostGoneNotice?.cancel();
    _hostGoneNotice = null;
    if (_hostGoneNoticeShown && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _hostGoneNoticeShown = false;
    }
    if (!mounted) return;
    _tableOpened = false;
    _tableIsHost = false;
    _starting = false;
    final current = _tableRoute;
    if (current != null && current.isCurrent) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    _tableRoute = null;
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    final isNetwork = widget.session is NetworkSalonSession;
    final network = isNetwork ? widget.session as NetworkSalonSession : null;
    // The host vanished mid-game: say it once in the thread, wait out the
    // grace, then fold the frozen mirror back to the lobby. If the host
    // comes back (reclaim by name), the hop below reopens the table.
    if (network != null && network.hostGone && _tableOpened) {
      if (!_hostGoneNoticeShown && _hostGoneFold == null) {
        _hostGoneNotice ??= Timer(hostGoneNoticeDelay, () {
          _hostGoneNotice = null;
          if (!mounted || !widget.session.hostGone) return;
          _hostGoneNoticeShown = true;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)!.systemHostGone),
              duration: hostGoneFoldDelay,
            ),
          );
          _hostGoneFold ??= Timer(hostGoneFoldDelay, _foldHostGoneTable);
        });
      }
    } else {
      _hostGoneNotice?.cancel();
      _hostGoneNotice = null;
      _hostGoneFold?.cancel();
      _hostGoneFold = null;
      if (_hostGoneNoticeShown) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        _hostGoneNoticeShown = false;
      }
    }
    // Guests (and any late host) hop to the table as soon as the Worker
    // confirms the round started.
    if (isNetwork &&
        widget.session.isStarting &&
        !_tableOpened &&
        !(network?.hostGone ?? false)) {
      _tableOpened = true;
      _pushTable(context);
    }
    // Mid-game host handover: this phone just inherited the engine (the
    // Worker moved hostSeat onto its seat). Fold the guest mirror — its
    // snapshots keep coming but nothing drives the table anymore — and
    // rebuild the engine from the last picture the host broadcast.
    if (isNetwork &&
        _tableOpened &&
        !_tableIsHost &&
        (network?.hostTakeover ?? false) &&
        widget.session.isStarting) {
      _tableIsHost = true;
      _tableOpened = false;
      final stale = _tableRoute;
      _tableRoute = null;
      if (stale != null && stale.isCurrent) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      _tableOpened = true;
      _pushTable(context);
    }
    // The game reached its standings: the Worker reopened the salon, the
    // table folds back to the tavern lobby so a new phone can join or the
    // table can replay.
    if (isNetwork && _tableOpened && !widget.session.isStarting) {
      _hostGoneFold?.cancel();
      _hostGoneFold = null;
      _tableOpened = false;
      _tableIsHost = false;
      // A finished start attempt must not bury the button: without this,
      // returning from a game left "la manche se prépare" greyed forever.
      _starting = false;
      final current = _tableRoute;
      if (current != null && current.isCurrent) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      _tableRoute = null;
    }
  }

  Route<void>? _tableRoute;

  /// Whether the open table route runs the host relay (true) or a guest
  /// mirror (false). The mid-game handover folds the mirror when this
  /// phone inherits the engine.
  bool _tableIsHost = false;

  bool get isHost => widget.session.role == SalonRole.host;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: TavernBackground(
        child: SafeArea(
          // The bottom belongs to the ReactionBar: it insets itself from
          // the raw view inset, which survives every SafeArea/MediaQuery
          // rewrite (the 3-button nav bar overlaps otherwise).
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    RoundIconButton(
                      icon: Icons.close,
                      semanticLabel: l10n.salonLeaveSemantic,
                      onPressed: () => _confirmLeave(context),
                      size: 42,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.salonCodeHeader(session.code),
                            style: AppTypography.inscription(
                              size: 18,
                              color: AppColors.brassBright,
                              letterSpacing: 2.4,
                            ),
                          ),
                          Text(
                            isHost ? l10n.salonHostRole : l10n.salonGuestRole,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    RoundIconButton(
                      icon: Icons.language,
                      semanticLabel: l10n.salonCopySemantic,
                      onPressed: () async {
                        await session.copyCode();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.salonCopied)),
                          );
                        }
                      },
                      size: 42,
                      highlighted: true,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      // SafeArea bottom is off: this scroll must clear the
                      // nav bar itself when the ReactionBar is hidden.
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        12 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 150,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (isHost) ...[
                              _ShareRow(session: session),
                              const SizedBox(height: 14),
                            ],
                            _PlayersCard(session: session, isHost: isHost),
                            const SizedBox(height: 16),
                            if (isHost) ...[
                              SalonSectionLabel(l10n.salonBotDifficultyTitle),
                              const SizedBox(height: 8),
                              for (final difficulty in BotDifficulty.values)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: BotDifficultyOption(
                                    difficulty: difficulty,
                                    selected: _botDifficulty == difficulty,
                                    onTap: () => setState(
                                      () => _botDifficulty = difficulty,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              RuleToggleCard(
                                icon: Icons.graphic_eq,
                                title: l10n.setupSalsaTitle,
                                hint: l10n.setupSalsaHint,
                                value: _salsa,
                                onChanged: (value) =>
                                    setState(() => _salsa = value),
                              ),
                              const SizedBox(height: 8),
                              RuleToggleCard(
                                icon: Icons.no_drinks_outlined,
                                title: l10n.setupMysteryTitle,
                                hint: l10n.setupMysteryHint,
                                value: _mysteryCup,
                                onChanged: (value) =>
                                    setState(() => _mysteryCup = value),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (isHost)
                              TavernButton(
                                label: _starting
                                    ? l10n.salonRoundPreparing
                                    : l10n.salonStartRound,
                                icon: _starting
                                    ? Icons.hourglass_top
                                    : Icons.sports_esports_outlined,
                                expand: true,
                                onPressed:
                                    session.players.length >= 2 &&
                                        !_starting &&
                                        !_tableOpened
                                    ? () => _openTable(context)
                                    : null,
                              ),
                            if (!isHost) ...[
                              const SizedBox(height: 8),
                              SalonHint(
                                widget.session.hostGone
                                    ? l10n.salonHostGoneHint
                                    : session.isSpectator
                                    ? l10n.salonSpectatorHint
                                    : l10n.salonWaitingHost,
                              ),
                              // Back from a mid-game leave: the table runs
                              // without this sailor — one tap re-takes the
                              // seat and reopens the mirror. A spectator
                              // has no seat to take back.
                              if (session.isStarting &&
                                  _tableOpened &&
                                  !session.isSpectator &&
                                  !widget.session.hostGone) ...[
                                const SizedBox(height: 10),
                                TavernButton(
                                  label: l10n.salonRejoinTable,
                                  icon: Icons.chair_alt,
                                  expand: true,
                                  onPressed: () => _pushTable(context),
                                ),
                              ],
                            ],
                            const SizedBox(height: 18),
                            SalonSectionLabel(l10n.salonFeedSection),
                            const SizedBox(height: 8),
                            AnimatedBuilder(
                              animation: BlockedPlayers.instance,
                              builder: (context, _) {
                                final messages = session.messages
                                    .where(
                                      (message) => !BlockedPlayers.instance
                                          .isBlocked(message.authorName),
                                    )
                                    .toList(growable: false);
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (!BlockedPlayers.instance.isEmpty)
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              l10n.salonBlockedCount(
                                                BlockedPlayers
                                                    .instance.names.length,
                                              ),
                                              style: TextStyle(
                                                color: AppColors.parchmentMuted,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                showBlockedPlayersSheet(context),
                                            child: Text(
                                              l10n.salonManageBlocked,
                                            ),
                                          ),
                                        ],
                                      ),
                                    for (final message in messages)
                                      GestureDetector(
                                        onLongPress: () => showMessageActions(
                                          context,
                                          message: message,
                                          session: session,
                                        ),
                                        child: SalonMessageBubble(
                                          message: message,
                                        ),
                                      ),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: openConductRules,
                                        icon: const Icon(
                                          Icons.shield_outlined,
                                          size: 14,
                                        ),
                                        label: Text(l10n.salonConductRules),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.brassDim,
                                          textStyle: TextStyle(
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (!session.isSpectator)
                ReactionBar(
                  players: session.players,
                  onSendReaction: session.sendReaction,
                  onSendChat: session.sendChat,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            l10n.salonLeaveTitle,
            style: AppTypography.inscription(
              size: 22,
              color: AppColors.parchment,
            ),
          ),
          content: Text(l10n.salonLeaveBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.salonLeaveStay),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.bloodBright,
              ),
              child: Text(l10n.salonLeaveQuit),
            ),
          ],
        );
      },
    );
    if (quit == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  /// Starts the round: sends `start` and, once the Worker accepts, opens
  /// the network table — relayed engine on the host, snapshot mirror on
  /// the guests. Local sessions navigate to their offline engine as before.
  Future<void> _openTable(BuildContext context) async {
    if (_starting || _tableOpened) return;
    setState(() => _starting = true);
    await widget.session.startGame();
    if (!context.mounted) return;
    if (!widget.session.isStarting) {
      if (mounted) setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.salonStartFailed)),
      );
      return;
    }
    // The started-listener may already have pushed the table.
    if (_tableOpened) return;
    _tableOpened = true;
    _pushTable(context);
  }

  /// Builds the table (host relay or guest mirror) and pushes the screen.
  void _pushTable(BuildContext context) {
    if (!context.mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);

    if (widget.session is! NetworkSalonSession) {
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(
            config: GameConfig(opponentCount: widget.session.bots.length),
          ),
        ),
      );
      return;
    }

    final network = widget.session as NetworkSalonSession;
    final names = [
      for (var seat = 0; seat < network.players.length; seat++)
        network.players.firstWhere((player) => player.seat == seat).name,
    ];

    if (network.role == SalonRole.host) {
      // Mid-game handover: rebuild the engine from the last picture the
      // previous host broadcast, identity deal, this phone keeps its own
      // seat. Fresh start: deal the seats every game.
      final snapshot = network.lastSnapshot;
      final restoring = network.hostTakeover && snapshot != null;
      network.hostTakeover = false;
      final tableNames = restoring
          ? [
              for (final raw
                  in (snapshot['players'] as List<dynamic>? ?? const []))
                if (raw is Map<String, dynamic>) '${raw['name'] ?? '?'}',
            ]
          : names;
      // Salon bots sit on those seats; the host controller plays them.
      final botSeats = {
        for (final player in network.players)
          if (player.isBot) player.seat,
      };
      final relay = HostGameRelay(
        session: network,
        names: tableNames,
        config: GameConfig(
          opponentCount: tableNames.length - 1,
          difficulty: _botDifficulty,
          // A takeover resumes the rules the table already plays.
          salsaEnabled: restoring ? snapshot['salsa'] == true : _salsa,
          mysteryCupEnabled: restoring
              ? snapshot['mystery'] == true
              : _mysteryCup,
        ),
        botSeats: botSeats,
        // Deal the seats every game: the host may sit anywhere.
        shuffleSeats: true,
        humanSalonSeat: network.you,
        initialSnapshot: restoring ? snapshot : null,
      );
      relay.start();
      final route = MaterialPageRoute<void>(
        builder: (_) =>
            GameScreen(controller: relay.controller, salonSession: network),
      );
      // Leaving the table — quit dialog or back after the standings —
      // folds the relay and tells the Worker the round is over.
      route.popped.then((_) {
        // The button must be tappable again once the lobby is back.
        if (mounted) setState(() => _starting = false);
        relay.dispose();
      });
      _tableIsHost = true;
      _tableRoute = route;
      navigator.push(route);
      return;
    }
    final guest = GuestGameController(
      config: GameConfig(opponentCount: names.length - 1),
      session: network,
      names: names,
    );
    // Back at the table (first hop or "reprendre ta place"): release the
    // bot that covered this seat while the sailor was away. Idempotent.
    network.sendGame(const <String, dynamic>{'kind': 'rejoin'});
    final route = MaterialPageRoute<void>(
      builder: (_) => GameScreen(controller: guest, salonSession: network),
    );
    // The GameScreen owns and disposes the mirror controller; this callback
    // only restores the lobby's start-button state after its route is gone.
    route.popped.then((_) {
      if (mounted) setState(() => _starting = false);
      // Leaving mid-game must not end the game for everyone: the seat
      // stays and the host's engine covers it until this sailor returns.
      // A pop after the standings (Worker already reopened) sends nothing.
      // A mid-game handover pops this mirror to replace it with the relay:
      // the new host must not abandon their own table.
      if (network.isStarting && network.role != SalonRole.host) {
        network.sendGame(const <String, dynamic>{'kind': 'abandon'});
      }
    });
    _tableIsHost = false;
    _tableRoute = route;
    navigator.push(route);
  }
}

class _ShareRow extends StatelessWidget {
  const _ShareRow({required this.session});

  final SalonSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.leather.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.brassDim.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Text(
            session.code,
            textAlign: TextAlign.center,
            style: AppTypography.inscription(
              size: 34,
              color: AppColors.brassBright,
              letterSpacing: 7,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RoundIconButton(
                icon: Icons.share_outlined,
                semanticLabel: l10n.salonShareSemantic,
                onPressed: session.shareCode,
                size: 44,
              ),
              const SizedBox(width: 6),
              RoundIconButton(
                icon: Icons.sms_outlined,
                semanticLabel: l10n.salonShareSmsSemantic,
                onPressed: session.writeOnSms,
                size: 44,
              ),
              const SizedBox(width: 6),
              RoundIconButton(
                icon: Icons.mail_outline,
                semanticLabel: l10n.salonShareMailSemantic,
                onPressed: session.writeOnMail,
                size: 44,
              ),
              const SizedBox(width: 6),
              RoundIconButton(
                icon: Icons.chat_outlined,
                semanticLabel: l10n.salonShareWhatsappSemantic,
                onPressed: session.shareOnWhatsapp,
                size: 44,
              ),
            ],
          ),
          const SizedBox(height: 6),
          SalonHint(l10n.salonShareHint),
        ],
      ),
    );
  }
}

class _PlayersCard extends StatelessWidget {
  const _PlayersCard({required this.session, required this.isHost});

  final SalonSession session;
  final bool isHost;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.leatherDeep.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.grain),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SalonSectionLabel(
            l10n.salonPlayersCount(session.players.length),
            trailing: isHost
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RoundIconButton(
                        icon: Icons.remove,
                        semanticLabel: l10n.salonRemoveBotSemantic,
                        onPressed: session.removeBot,
                        size: 38,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${session.bots.length}',
                        style: AppTypography.inscription(
                          size: 15,
                          color: AppColors.brassBright,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(width: 6),
                      RoundIconButton(
                        icon: Icons.add,
                        semanticLabel: l10n.salonAddBotSemantic,
                        onPressed: session.addBot,
                        size: 38,
                      ),
                    ],
                  )
                : null,
          ),
          const SizedBox(height: 8),
          for (final player in session.players)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    player.isBot ? Icons.smart_toy_outlined : Icons.person,
                    size: 17,
                    color: player.isHost
                        ? AppColors.brassBright
                        : AppColors.parchmentDim,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      !player.isBot && player.seat == 0
                          ? '${player.name} ${l10n.salonYouSuffix}'
                          : player.name,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: AppColors.parchment, fontSize: 14),
                    ),
                  ),
                  if (player.isHost)
                    Text(
                      l10n.salonHostBadge,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.brass),
                    )
                  else if (player.isBot)
                    Text(
                      l10n.salonBotBadge,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.parchmentDim),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
