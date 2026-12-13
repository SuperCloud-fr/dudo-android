import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/bot_brain.dart';
import '../logic/perudo_rules.dart';
import '../models/bid.dart';
import '../models/game_config.dart';
import '../models/player.dart';
import '../models/table_event.dart';

/// Owns one game from the first peek to the final handshake. The UI listens
/// and animates; it never decides what is legal.
class GameController extends ChangeNotifier {
  GameController({
    required this.config,
    Random? random,
    this.botDelay = const Duration(milliseconds: 820),
    this.autoPlayBots = true,
    this.tableNames,
    this.roundSeeds,
    this.autoStartRound = true,
    this.botSeats = const <int>{},
    this.turnTimeout = const Duration(seconds: 60),
    this.enforceTurnTimeout = true,
    int? humanSeat,
    this.shuffleSeats = false,
    this.humanName = 'Toi',
  }) : random = random ?? Random(),
       humanSeat =
           humanSeat ??
           _defaultHumanSeat(
             shuffleSeats: shuffleSeats,
             tableNames: tableNames,
             opponents: config.opponentCount,
             random: random,
           ) {
    _buildPlayers();
    if (autoStartRound) {
      _startRound(starterSeat: this.humanSeat);
    }
  }

  final GameConfig config;
  final Random random;
  final Duration botDelay;
  final bool autoPlayBots;

  /// Seat names in seat order (seat 0 included). When provided, the table
  /// is built from these names with no bots — network games drive every
  /// seat from outside (WS commands / snapshots).
  final List<String>? tableNames;

  /// Optional per-round seed source. When provided, every round's dice are
  /// rolled with `Random(seed)` so remote players replaying the same seed
  /// get the exact same dice; solo games keep their inner `random`.
  final int Function()? roundSeeds;

  /// False for network guests: the first snapshot builds the round.
  final bool autoStartRound;

  /// Network tables only: salon seats that sit as bots. Empty for solo
  /// (the config adds bots) and for guest mirrors (nothing plays locally).
  /// A listed seat is driven by this controller's bot loop.
  final Set<int> botSeats;

  /// Engine seats whose human is gone (socket dropped or quit mid-game):
  /// this controller drives them with the bot brain until their player
  /// returns — reclaim by name, or "reprendre ta place" from the lobby.
  /// A guest is only puppeted once they are actually gone, never while
  /// they play on their own phone.
  final Set<int> _awaySeats = <int>{};

  /// Replaces the away set (the host relay diffs the salon state). A
  /// no-op when nothing changed, so salon frames never re-notify.
  void setAwaySeats(Set<int> seats) {
    if (_awaySeats.length == seats.length && _awaySeats.containsAll(seats)) {
      return;
    }
    _awaySeats
      ..clear()
      ..addAll(seats);
    _notify();
  }

  /// True when this controller plays any seat by itself: explicit salon
  /// bots or seats abandoned mid-game.
  bool get _botsActive => autoPlayBots || _awaySeats.isNotEmpty;

  /// Test/debug view: engine seats currently covered while their human
  /// is away.
  @visibleForTesting
  Iterable<int> get awaySeats => List.of(_awaySeats);

  /// How long a human turn may sit untouched before the table moves
  /// without its player (issue #7: an AFK pirate must not stall the sea,
  /// solo table or online salon). Zero disables it entirely.
  final Duration turnTimeout;

  /// False for guest mirrors: the host engine is the one guarding time;
  /// a mirror would fight it with its own fallback.
  final bool enforceTurnTimeout;

  /// Engine seat of the local player. Solo tables keep the human at seat
  /// 0 unless shuffled; on a network table the relay deals the seats, so
  /// the host phone may own any engine seat. Guest mirrors stay at 0 —
  /// their local view is re-based ("me" = seat 0) before it ever lands.
  final int humanSeat;

  /// Solo tables only: deal the human a random seat and shuffle the bot
  /// crew around them, so the seating (and with it the turn order)
  /// changes from one game to the next. Network tables shuffle at the
  /// relay instead, where the salon-seat mapping lives.
  final bool shuffleSeats;

  /// Nom du siège humain en solo (« Toi », ou « You » pour les captures
  /// anglaises). Sans effet sur les tables réseau.
  final String humanName;

  /// Seat the solo human gets when shuffled; zero otherwise.
  static int _defaultHumanSeat({
    required bool shuffleSeats,
    required List<String>? tableNames,
    required int opponents,
    required Random? random,
  }) {
    if (!shuffleSeats || tableNames != null) return 0;
    return (random ?? Random()).nextInt(opponents + 1);
  }

  final List<Player> players = <Player>[];
  final List<TableEvent> journal = <TableEvent>[];

  GamePhase phase = GamePhase.peek;
  int round = 0;
  bool palifico = false;

  /// Mystery cup (optional house rule): extra hidden dice that count in every
  /// bid and every challenge, but never bid. The cup holds as many dice as
  /// the best-supplied live sailor, and only shrinks when that top count
  /// itself drops (a gain never feeds it, a mere tie never drains it).
  int mysteryDiceCount = 0;
  List<int> mysteryDice = const <int>[];

  /// Set when a live seat reaches one die this round; the next round is
  /// palifico, and only that one (a seat sitting at one die after its
  /// palifico round plays with normal rules again).
  bool _palificoPending = false;
  int starter = 0;
  int currentPlayer = 0;
  Bid? currentBid;
  ChallengeOutcome? outcome;
  bool outcomeApplied = false;
  GameResult? result;

  /// Seed of the dice currently on the table (network games only).
  int? lastRoundSeed;

  Timer? _botTimer;
  Timer? _turnTimer;
  Timer? _spectatorTimer;
  bool _disposed = false;
  bool _paused = false;
  int _nextStarter = 0;

  Player get human => players[humanSeat];

  /// Players in display order: "me" first, then clockwise (seat order).
  /// Solo tables and host engines may have the human away from seat 0;
  /// guest mirrors are already re-based, so this is the identity there.
  List<Player> get tableOrder => [
    for (var index = 0; index < players.length; index++)
      players[(humanSeat + index) % players.length],
  ];

  /// Difficulty the table displays: the config's, or the one the host's
  /// snapshots carry — guest mirrors and restored engines follow the
  /// host's setting, not the local one.
  BotDifficulty? _difficultyOverride;
  BotDifficulty get displayedDifficulty =>
      _difficultyOverride ?? config.difficulty;
  bool get isHumanTurn =>
      phase == GamePhase.bidding && currentPlayer == humanSeat;

  /// Whether this device may advance the private-peek screen into bidding.
  /// In solo play and on the authoritative host this is true; salon guests
  /// wait for the host to start the shared bidding phase.
  bool get canBeginBiddingFromPeek => true;
  bool get canHumanChallenge =>
      isHumanTurn && currentBid != null && currentBid!.playerSeat != humanSeat;
  bool get canHumanCalza => canHumanChallenge && config.calzaEnabled;
  bool get hasBid => currentBid != null;

  bool get mysteryCupEnabled => config.mysteryCupEnabled;

  /// True when this phone may send a bid right now. Salsa opens raising to
  /// every live seat; dudo and calza keep the obligated seat.
  bool get salsaEnabled => config.salsaEnabled;
  bool get canHumanBid =>
      phase == GamePhase.bidding &&
      human.isAlive &&
      (isHumanTurn || salsaEnabled) &&
      defaultHumanBid != null;

  int get totalDice {
    var total = mysteryDiceCount;
    for (final player in players) {
      if (player.isAlive) total += player.diceCount;
    }
    return total;
  }

  /// Wish of the best-supplied live sailor: the mystery cup mirrors it.
  int get topDiceCount => players.fold(
    0,
    (top, player) => player.diceCount > top ? player.diceCount : top,
  );

  List<Bid> get humanLegalBids => PerudoRules.legalBids(
    previous: currentBid,
    totalDice: totalDice,
    playerSeat: humanSeat,
    palifico: palifico,
  );

  Bid? get defaultHumanBid => PerudoRules.suggestedRaise(
    previous: currentBid,
    totalDice: totalDice,
    playerSeat: humanSeat,
    palifico: palifico,
  );

  List<TableEvent> get roundEvents =>
      journal.where((event) => event.round == round).toList(growable: false);

  void _buildPlayers() {
    if (tableNames != null) {
      // Network table: one seat per salon player, all driven externally.
      // Only the relay-dealt [humanSeat] reads as "Toi" — the other humans
      // are guests on their own phones and must keep their names (two
      // "Toi" bug). Bots stay identified by [botSeats], not this flag.
      for (var seat = 0; seat < tableNames!.length; seat++) {
        final profile = crew[seat % crew.length];
        players.add(
          Player(
            seat: seat,
            name: tableNames![seat],
            isHuman: seat == humanSeat,
            sigil: profile.sigil,
            accent: profile.accent,
            nerve: profile.nerve,
          ),
        );
      }
      return;
    }
    // Solo table: the human sits at [humanSeat] (seat 0 unless shuffled)
    // and the bot crew fills the remaining seats, crew order shuffled too
    // so the whole seating changes from one game to the next.
    final crewOrder = List.of(crew);
    if (shuffleSeats) crewOrder.shuffle(random);
    var botIndex = 0;
    for (var seat = 0; seat <= config.opponentCount; seat++) {
      if (seat == humanSeat) {
        players.add(
          Player(
            seat: seat,
            name: humanName,
            isHuman: true,
            sigil: 5,
            accent: 3,
            nerve: 0,
          ),
        );
        continue;
      }
      final profile = crewOrder[botIndex % crewOrder.length];
      botIndex++;
      players.add(
        Player(
          seat: seat,
          name: config.botNameOverride ?? profile.name,
          isHuman: false,
          sigil: profile.sigil,
          accent: profile.accent,
          nerve: profile.nerve,
        ),
      );
    }
  }

  void _startRound({required int starterSeat}) {
    final seed = roundSeeds?.call();
    lastRoundSeed = seed;
    final roundRandom = seed == null ? null : Random(seed);
    int Function() nextDie;
    if (roundRandom == null) {
      nextDie = () => 1 + random.nextInt(6);
    } else {
      nextDie = () => 1 + roundRandom.nextInt(6);
    }
    round++;
    currentBid = null;
    outcome = null;
    outcomeApplied = false;
    phase = GamePhase.peek;
    palifico = _palificoPending;
    _palificoPending = false;
    if (mysteryCupEnabled) {
      // Mirrors the best-supplied sailor; it never gains, so a calza bump
      // never feeds it, and it drops at the deal after the top count falls.
      final top = topDiceCount;
      mysteryDiceCount = mysteryDiceCount == 0 ? top : min(mysteryDiceCount, top);
    } else {
      mysteryDiceCount = 0;
    }
    for (final player in players) {
      if (player.isAlive) {
        player.roll(nextDie);
      } else {
        // No stale cup from a previous round behind the spectator screen.
        player.dice = const <int>[];
      }
    }
    // Rolled after every seat, so the seed replay stays in lockstep: the
    // mystery dice always come last in the sequence, like on the mirrors.
    mysteryDice = List<int>.generate(mysteryDiceCount, (_) => nextDie());
    currentPlayer = _firstAliveFrom(starterSeat);
    starter = currentPlayer;
    _nextStarter = currentPlayer;
    _cancelBot();
    _notify();
  }

  /// Called when the human has looked at their cup and is ready to play.
  void beginBidding() {
    if (phase != GamePhase.peek) return;
    phase = GamePhase.bidding;
    currentPlayer = starter;
    _notify();
  }

  bool submitHumanBid(Bid bid) {
    if (!canHumanBid) return false;
    return _placeBid(bid, seat: humanSeat);
  }

  bool callHumanDudo() {
    if (!canHumanChallenge) return false;
    _resolveChallenge(ChallengeKind.dudo, currentPlayer);
    return true;
  }

  bool callHumanCalza() {
    if (!canHumanCalza) return false;
    _resolveChallenge(ChallengeKind.calza, currentPlayer);
    return true;
  }

  // ------------------------------------------------------- seat commands
  // Network games drive every seat from the outside: the guest's WS
  // commands land here (validated against the current turn), and the
  // saloon-shaped outcome is broadcast back as a snapshot.

  bool seatBid(int seat, Bid bid) {
    if (phase != GamePhase.bidding) return false;
    if (seat < 0 || seat >= players.length || !players[seat].isAlive) {
      return false;
    }
    // Salsa: any live seat may raise; without it only the obligated one.
    if (seat != currentPlayer && !salsaEnabled) return false;
    return _placeBid(bid, seat: seat);
  }

  bool seatDudo(int seat) {
    if (seat != currentPlayer) return false;
    if (currentBid == null || currentBid!.playerSeat == seat) return false;
    _resolveChallenge(ChallengeKind.dudo, seat);
    return true;
  }

  bool seatCalza(int seat, bool calzaEnabled) {
    if (seat != currentPlayer || !calzaEnabled) return false;
    if (currentBid == null || currentBid!.playerSeat == seat) return false;
    _resolveChallenge(ChallengeKind.calza, seat);
    return true;
  }

  bool seatNextRound(int seat) {
    if (phase != GamePhase.roundOver) return false;
    // Any live seat may wave the round forward; the host triggers it.
    nextRound();
    return true;
  }

  bool seatRematch() {
    if (phase != GamePhase.gameOver) return false;
    rematch();
    return true;
  }

  bool _placeBid(Bid bid, {int? seat}) {
    if (phase != GamePhase.bidding) return false;
    final bidder = seat ?? currentPlayer;
    if (bidder < 0 || bidder >= players.length || !players[bidder].isAlive) {
      return false;
    }
    final normalized = bid.copyWith(playerSeat: bidder);
    final legal = PerudoRules.isLegalRaise(
      previous: currentBid,
      next: normalized,
      totalDice: totalDice,
      palifico: palifico,
    );
    if (!legal) return false;

    currentBid = normalized;
    journal.add(
      TableEvent(
        round: round,
        playerSeat: bidder,
        kind: TableEventKind.bid,
        bid: normalized,
      ),
    );
    // The obligation follows the sailor who just spoke: a Salsa preemption
    // hands the next natural seat the job of answering if nobody jumps in.
    _advanceTurnFrom(bidder);
    return true;
  }

  void _advanceTurn() {
    if (phase != GamePhase.bidding) return;
    _advanceTurnFrom(currentPlayer);
  }

  void _advanceTurnFrom(int seat) {
    if (phase != GamePhase.bidding) return;
    currentPlayer = _nextAliveFrom(seat);
    _notify();
  }

  /// Executes one bot decision. The screen calls this through a timer, while
  /// tests can drive it directly with [autoPlayBots] disabled.
  void performBotMove() {
    _botTimer?.cancel();
    _botTimer = null;
    if (_disposed || phase != GamePhase.bidding) return;
    if (!_seatIsBot(currentPlayer)) return;
    final player = players[currentPlayer];

    final brain = BotBrain(difficulty: config.difficulty, random: random);
    final action = brain.decide(
      ownDice: player.dice,
      totalDice: totalDice,
      selfSeat: player.seat,
      currentBid: currentBid,
      calzaEnabled: config.calzaEnabled,
      nerve: player.nerve,
      palifico: palifico,
    );

    switch (action) {
      case BidAction(:final bid):
        if (!_placeBid(bid)) {
          _fallbackBotMove(player.seat);
        }
      case DudoAction():
        if (currentBid != null && currentBid!.playerSeat != player.seat) {
          _resolveChallenge(ChallengeKind.dudo, player.seat);
        } else {
          _fallbackBotMove(player.seat);
        }
      case CalzaAction():
        if (config.calzaEnabled &&
            currentBid != null &&
            currentBid!.playerSeat != player.seat) {
          _resolveChallenge(ChallengeKind.calza, player.seat);
        } else {
          _fallbackBotMove(player.seat);
        }
    }
  }

  void _fallbackBotMove(int seat) {
    final fallback = PerudoRules.defaultRaise(
      previous: currentBid,
      totalDice: totalDice,
      playerSeat: seat,
      palifico: palifico,
    );
    if (fallback != null && _placeBid(fallback)) return;
    if (currentBid != null && currentBid!.playerSeat != seat) {
      _resolveChallenge(ChallengeKind.dudo, seat);
    } else {
      _advanceTurn();
    }
  }

  void _resolveChallenge(ChallengeKind kind, int callerSeat) {
    final bid = currentBid;
    if (bid == null) return;

    final allDice = <int>[];
    for (final player in players) {
      if (player.isAlive) allDice.addAll(player.dice);
    }
    // The mystery cup's dice are on the table like everyone else's.
    allDice.addAll(mysteryDice);
    final actual = PerudoRules.countForFace(
      allDice,
      bid.face,
      palifico: palifico,
    );
    final exact = actual == bid.quantity;
    final callerWon = kind == ChallengeKind.dudo
        ? actual < bid.quantity
        : exact;

    final int? loserSeat;
    if (kind == ChallengeKind.dudo) {
      loserSeat = callerWon ? bid.playerSeat : callerSeat;
    } else {
      loserSeat = callerWon ? null : callerSeat;
    }
    final gainSeat = kind == ChallengeKind.calza && callerWon
        ? callerSeat
        : null;
    final gainCapped =
        gainSeat != null &&
        players[gainSeat].diceCount >= PerudoRules.maxDicePerPlayer;

    outcome = ChallengeOutcome(
      bid: bid,
      callerSeat: callerSeat,
      kind: kind,
      actualCount: actual,
      exact: exact,
      callerWon: callerWon,
      loserSeat: loserSeat,
      gainSeat: gainSeat,
      gainedDie: gainSeat != null && !gainCapped,
      gainCapped: gainCapped,
    );
    journal.add(
      TableEvent(
        round: round,
        playerSeat: callerSeat,
        kind: kind == ChallengeKind.dudo
            ? TableEventKind.dudo
            : TableEventKind.calza,
      ),
    );
    phase = GamePhase.reveal;
    _cancelBot();
    _notify();
  }

  /// Applies the consequence of the reveal and either opens the next round or
  /// ends the game when only one pirate still has dice.
  void applyOutcome() {
    final current = outcome;
    if (phase != GamePhase.reveal || current == null) return;

    // A live seat that ends this challenge on exactly one die — and was not
    // already palifico — locks the next round into palifico.
    final alreadyAtOne = players
        .where((player) => player.isAlive && player.diceCount == 1)
        .map((player) => player.seat)
        .toSet();

    if (current.loserSeat != null) {
      players[current.loserSeat!].loseDie();
    }
    if (current.gainSeat != null && current.gainedDie) {
      players[current.gainSeat!].gainDie();
    }
    outcomeApplied = true;
    _palificoPending = players.any(
      (player) =>
          player.isAlive &&
          player.diceCount == 1 &&
          !alreadyAtOne.contains(player.seat),
    );

    if (current.kind == ChallengeKind.calza && current.callerWon) {
      _nextStarter = current.callerSeat;
    } else if (current.loserSeat != null &&
        players[current.loserSeat!].isAlive) {
      _nextStarter = current.loserSeat!;
    } else if (current.loserSeat != null) {
      _nextStarter = _nextAliveFrom(current.loserSeat!);
    } else {
      _nextStarter = _nextAliveFrom(current.callerSeat);
    }

    final alive = players.where((player) => player.isAlive).toList();
    // The table plays on until a single pirate still has dice — an
    // eliminated player watches the rest of the round (multiplayer: the
    // host's own elimination must NOT end the game for everyone).
    if (alive.length <= 1) {
      _finishGame();
    } else {
      phase = GamePhase.roundOver;
    }
    _notify();
  }

  void nextRound() {
    if (phase != GamePhase.roundOver) return;
    _startRound(starterSeat: _nextStarter);
  }

  void rematch() {
    _cancelBot();
    for (final player in players) {
      player.diceCount = PerudoRules.maxDicePerPlayer;
      player.dice = const <int>[];
    }
    round = 0;
    journal.clear();
    currentBid = null;
    outcome = null;
    outcomeApplied = false;
    result = null;
    _nextStarter = humanSeat;
    _startRound(starterSeat: humanSeat);
  }

  void _finishGame() {
    final alive = players.where((player) => player.isAlive).toList();
    final winner = alive.isEmpty
        ? players.first
        : alive.reduce((a, b) => a.diceCount >= b.diceCount ? a : b);
    final humanWon = human.isAlive && alive.length == 1;
    final standings = List<Player>.from(players)
      ..sort((a, b) {
        final byDice = b.diceCount.compareTo(a.diceCount);
        if (byDice != 0) return byDice;
        return a.seat.compareTo(b.seat);
      });
    result = GameResult(
      humanWon: humanWon,
      winnerSeat: winner.seat,
      rounds: round,
      humanDiceLeft: human.diceCount,
      standings: standings.map((player) => player.seat).toList(),
    );
    phase = GamePhase.gameOver;
    _cancelBot();
  }

  int _nextAliveFrom(int seat) {
    for (var offset = 1; offset <= players.length; offset++) {
      final candidate = (seat + offset) % players.length;
      if (players[candidate].isAlive) return candidate;
    }
    return seat;
  }

  int _firstAliveFrom(int seat) {
    if (players[seat].isAlive) return seat;
    return _nextAliveFrom(seat);
  }

  /// Stops the bots while a modal is open, so the table does not move behind
  /// the player's back. The current turn is preserved.
  void pauseBots() {
    _paused = true;
    _cancelBot();
  }

  void resumeBots() {
    _paused = false;
    _scheduleBot();
    _scheduleTurnTimeout();
    _scheduleSpectatorAdvance();
  }

  /// Seats this engine plays by itself: explicit salon bots, abandoned
  /// seats whose human is gone, or (offline table) every non-human seat.
  /// Guests are NOT bots — they play on their own phones and must never
  /// be puppeted here.
  bool _seatIsBot(int seat) =>
      botSeats.contains(seat) ||
      _awaySeats.contains(seat) ||
      (tableNames == null && !players[seat].isHuman);

  void _scheduleBot() {
    if (!_botsActive || _disposed || _paused) return;
    _botTimer?.cancel();
    _botTimer = null;
    if (phase != GamePhase.bidding) return;
    if (!_seatIsBot(currentPlayer)) return;
    final delay = botDelay + Duration(milliseconds: random.nextInt(360));
    _botTimer = Timer(delay, () {
      _botTimer = null;
      if (_disposed) return;
      performBotMove();
    });
  }

  /// Arms the AFK guard when a human seat owns the turn (issue #7). Every
  /// table change re-arms it, so the clock really measures "nothing moved
  /// for [turnTimeout]", not "your turn lasted [turnTimeout]". Paused while
  /// a modal keeps the table open (rules, journal, leave-game check).
  void _scheduleTurnTimeout() {
    _turnTimer?.cancel();
    _turnTimer = null;
    if (!enforceTurnTimeout || _disposed || _paused) return;
    if (turnTimeout <= Duration.zero) return;
    if (phase != GamePhase.bidding) return;
    // The guard covers every human seat — the host's own seat AND the
    // guests (issue #7): only the bots are excluded, they act themselves.
    if (_seatIsBot(currentPlayer)) return;
    _turnTimer = Timer(turnTimeout, _enforceTurnTimeout);
  }

  /// The turn's owner stayed silent for [turnTimeout]: the table moves on
  /// with the cheapest legal raise, exactly like a bot's safety net. If no
  /// raise fits, dudo; if even that is impossible, the turn simply passes.
  void _enforceTurnTimeout() {
    _turnTimer = null;
    if (_disposed || _paused) return;
    if (phase != GamePhase.bidding || _seatIsBot(currentPlayer)) return;
    _fallbackBotMove(currentPlayer);
  }

  /// Test hook: fires the AFK guard now instead of after [turnTimeout].
  @visibleForTesting
  void enforceTurnTimeoutNow() => _enforceTurnTimeout();

  void _notify() {
    if (_disposed) return;
    notifyListeners();
    _scheduleBot();
    _scheduleTurnTimeout();
    _scheduleSpectatorAdvance();
  }

  /// A table with no human seat left plays itself: the eliminated local
  /// player only watches, and the engine waves each phase along after a
  /// short read — no tapping through the last rounds between bots.
  void _scheduleSpectatorAdvance() {
    _spectatorTimer?.cancel();
    _spectatorTimer = null;
    if (!_botsActive || _disposed || _paused) return;
    if (human.isAlive) return;
    if (players.where((player) => player.isAlive).length <= 1) return;
    final Duration wait;
    switch (phase) {
      case GamePhase.peek:
        wait = const Duration(milliseconds: 1200);
      case GamePhase.reveal:
        wait = const Duration(milliseconds: 1800);
      case GamePhase.roundOver:
        wait = const Duration(milliseconds: 900);
      default:
        return;
    }
    _spectatorTimer = Timer(wait, () {
      _spectatorTimer = null;
      switch (phase) {
        case GamePhase.peek:
          beginBidding();
        case GamePhase.reveal:
          applyOutcome();
        case GamePhase.roundOver:
          nextRound();
        default:
          break;
      }
    });
  }

  void _cancelBot() {
    _botTimer?.cancel();
    _botTimer = null;
    _turnTimer?.cancel();
    _turnTimer = null;
    _spectatorTimer?.cancel();
    _spectatorTimer = null;
  }

  // ------------------------------------------------- snapshot application

  /// Rebuilds the table state from a host broadcast. Seats are SALON seats
  /// in the payload; [mySeat] is this engine's own salon seat in that
  /// numbering (identity deal ⇒ 0), [humanLocal] the local seat rendered as
  /// "Toi" (-1 for a spectator view with no owner).
  ///
  /// Shared by the guest mirror (re-based view, "me" first) and the
  /// mid-game host handover (identity deal: the takeover phone rebuilds
  /// the engine exactly where the previous host left it).
  void applySnapshotPayload(
    Map<String, dynamic> snapshot, {
    required int mySeat,
    required int humanLocal,
  }) {
    final salonPlayers = snapshot['players'] as List<dynamic>? ?? const [];
    final size = salonPlayers.length;
    if (size == 0) return;
    int reb(int salonSeat) => ((salonSeat - mySeat) % size + size) % size;

    // --- players, salon names preserved, ordering "me first".
    final diceCounts = List<int>.filled(size, 0);
    final playerNames = List<String>.filled(size, '');
    // Roll order = the snapshot's own order (the host's engine seats):
    // the host rolled its players list in that order, so the same seed
    // replayed in the same order yields the same dice on every phone.
    final salonRollOrder = <int>[];
    for (final raw in salonPlayers) {
      if (raw is! Map<String, dynamic>) continue;
      final salonSeat = (raw['seat'] as num?)?.toInt() ?? -1;
      if (salonSeat < 0 || salonSeat >= size) continue;
      diceCounts[salonSeat] = (raw['diceCount'] as num?)?.toInt() ?? 0;
      playerNames[salonSeat] = '${raw['name'] ?? '?'}';
      salonRollOrder.add(salonSeat);
    }
    players
      ..clear()
      ..addAll([
        for (var local = 0; local < size; local++)
          Player(
            seat: local,
            name: playerNames[(local + mySeat) % size],
            // Only [humanLocal] is the human at this table. Every other row
            // shows a real name — marking everyone human made the reveal,
            // the standings and the journal read "Toi" on every line.
            isHuman: local == humanLocal,
            sigil: crew[local % crew.length].sigil,
            accent: crew[local % crew.length].accent,
            nerve: crew[local % crew.length].nerve,
          ),
      ]);
    for (var local = 0; local < size; local++) {
      players[local].diceCount = diceCounts[(local + mySeat) % size];
    }

    // --- phases and table numbers.
    final phaseName = '${snapshot['phase'] ?? 'peek'}';
    phase = GamePhase.values.firstWhere(
      (phase) => phase.name == phaseName,
      orElse: () => GamePhase.peek,
    );
    round = (snapshot['round'] as num?)?.toInt() ?? round;
    palifico = snapshot['palifico'] as bool? ?? false;
    starter = reb((snapshot['starter'] as num?)?.toInt() ?? 0);
    currentPlayer = reb((snapshot['currentPlayer'] as num?)?.toInt() ?? 0);

    // --- deterministic dice for every snapshot that carries a seed. The
    // derivation is idempotent: the same seed plus the same counts always
    // yields the same rolls, so we re-derive on EVERY snapshot instead of
    // only on change — the players list is rebuilt here too, and without
    // the re-roll the second snapshot would wipe the first one's dice and
    // leave the guest staring at the empty-tray placeholder (five pacos),
    // which is exactly what happened on the phones.
    mysteryDiceCount = (snapshot['mysteryDice'] as num?)?.toInt() ?? 0;
    final seedRaw = snapshot['seed'];
    if (seedRaw is num) {
      _deriveDice(
        seedRaw.toInt(),
        salonDiceCounts: diceCounts,
        salonRollOrder: salonRollOrder,
        salonStart: mySeat,
        mysteryCount: mysteryDiceCount,
      );
    }

    // --- bid, journal, outcome, result.
    final bidRaw = snapshot['bid'];
    currentBid = bidRaw is Map<String, dynamic> ? _localBid(bidRaw, reb) : null;
    journal
      ..clear()
      ..addAll([
        for (final raw in snapshot['journal'] as List<dynamic>? ?? [])
          if (raw is Map<String, dynamic>) _journalEvent(raw, reb),
      ]);

    final outcomeRaw = snapshot['outcome'];
    outcome = outcomeRaw is Map<String, dynamic>
        ? _outcome(outcomeRaw, reb)
        : null;
    outcomeApplied =
        phase == GamePhase.roundOver || phase == GamePhase.gameOver;

    final resultRaw = snapshot['result'];
    final difficultyName = snapshot['difficulty'];
    if (difficultyName is String) {
      _difficultyOverride = BotDifficulty.values.firstWhere(
        (difficulty) => difficulty.name == difficultyName,
        orElse: () => config.difficulty,
      );
    }
    final humanAlive = humanLocal >= 0 && humanLocal < size;
    if (resultRaw is Map<String, dynamic>) {
      final winnerLocal = reb((resultRaw['winnerSeat'] as num?)?.toInt() ?? 0);
      result = GameResult(
        humanWon:
            winnerLocal == humanLocal &&
            humanAlive &&
            players[humanLocal].isAlive,
        winnerSeat: winnerLocal,
        rounds: (resultRaw['rounds'] as num?)?.toInt() ?? round,
        humanDiceLeft: humanAlive ? players[humanLocal].diceCount : 0,
        standings: [
          for (final salonSeat
              in resultRaw['standings'] as List<dynamic>? ?? [])
            reb((salonSeat as num).toInt()),
        ],
      );
    } else {
      result = null;
    }

    notifyListeners();
  }

  /// Rolls every seat's dice in SNAPSHOT order (the host's engine seats),
  /// then the mystery cup, and assigns each roll to the re-based local seat.
  /// Values are kept for the reveal overlays; the UI only ever shows "my"
  /// dice.
  void _deriveDice(
    int seed, {
    required List<int> salonDiceCounts,
    required List<int> salonRollOrder,
    required int salonStart,
    int mysteryCount = 0,
  }) {
    final rolling = Random(seed);
    final diceBySalonSeat = List<List<int>?>.filled(
      salonDiceCounts.length,
      null,
      growable: false,
    );
    for (final salonSeat in salonRollOrder) {
      final count = salonDiceCounts[salonSeat];
      if (count <= 0) continue;
      diceBySalonSeat[salonSeat] = List<int>.generate(
        count,
        (_) => 1 + rolling.nextInt(6),
      );
    }
    // The host rolls its mystery cup last: same seed, same tail.
    final mystery = List<int>.generate(
      mysteryCount,
      (_) => 1 + rolling.nextInt(6),
    );
    mysteryDice = mystery;
    for (var local = 0; local < players.length; local++) {
      final salonSeat = (local + salonStart) % players.length;
      players[local].dice = List<int>.of(
        diceBySalonSeat[salonSeat] ?? const <int>[],
      );
    }
  }

  Bid _localBid(Map<String, dynamic> raw, int Function(int salon) rebase) {
    return Bid(
      quantity: (raw['q'] as num?)?.toInt() ?? 0,
      face: (raw['f'] as num?)?.toInt() ?? 1,
      playerSeat: rebase((raw['s'] as num?)?.toInt() ?? 0),
    );
  }

  TableEvent _journalEvent(Map<String, dynamic> raw, int Function(int) reb) {
    final bidRaw = raw['b'];
    final callerSeat = reb((raw['s'] as num?)?.toInt() ?? 0);
    return TableEvent(
      round: (raw['r'] as num?)?.toInt() ?? 0,
      playerSeat: callerSeat,
      kind: raw['k'] == 'dudo'
          ? TableEventKind.dudo
          : raw['k'] == 'calza'
          ? TableEventKind.calza
          : TableEventKind.bid,
      bid: bidRaw is Map<String, dynamic>
          ? Bid(
              quantity: (bidRaw['q'] as num?)?.toInt() ?? 0,
              face: (bidRaw['f'] as num?)?.toInt() ?? 1,
              playerSeat: callerSeat,
            )
          : null,
    );
  }

  ChallengeOutcome _outcome(Map<String, dynamic> raw, int Function(int) reb) {
    final bidRaw = (raw['bid'] as Map<String, dynamic>?) ?? const {};
    return ChallengeOutcome(
      bid: _localBid(bidRaw, reb),
      callerSeat: reb((raw['caller'] as num?)?.toInt() ?? 0),
      kind: raw['kind'] == 'calza' ? ChallengeKind.calza : ChallengeKind.dudo,
      actualCount: (raw['actual'] as num?)?.toInt() ?? 0,
      exact: raw['exact'] as bool? ?? false,
      callerWon: raw['callerWon'] as bool? ?? false,
      loserSeat: raw['loser'] == null
          ? null
          : reb((raw['loser'] as num).toInt()),
      gainSeat: raw['gain'] == null ? null : reb((raw['gain'] as num).toInt()),
      gainedDie: raw['gained'] as bool? ?? false,
      gainCapped: raw['gainCapped'] as bool? ?? false,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelBot();
    super.dispose();
  }
}
