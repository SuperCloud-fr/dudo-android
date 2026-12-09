import 'dart:math';

import 'package:dudo/game/logic/perudo_rules.dart';
import 'package:dudo/game/models/bid.dart';
import 'package:dudo/game/models/game_config.dart';
import 'package:dudo/game/models/table_event.dart';
import 'package:dudo/game/state/game_controller.dart';
import 'package:dudo/salon/network_game.dart';
import 'package:flutter_test/flutter_test.dart';

GameController table({
  bool mystery = true,
  int seed = 11,
  int opponents = 2,
  int Function()? roundSeeds,
}) {
  final controller = GameController(
    config: GameConfig(
      opponentCount: opponents,
      calzaEnabled: true,
      mysteryCupEnabled: mystery,
    ),
    random: Random(seed),
    roundSeeds: roundSeeds,
    autoPlayBots: false,
    enforceTurnTimeout: false,
    humanSeat: 0,
  );
  controller.beginBidding();
  return controller;
}

ChallengeOutcome outcomeOn(
  GameController controller, {
  required int loserSeat,
}) {
  return ChallengeOutcome(
    bid: const Bid(quantity: 3, face: 2, playerSeat: 1),
    callerSeat: 1,
    kind: ChallengeKind.dudo,
    actualCount: 1,
    exact: false,
    callerWon: true,
    loserSeat: loserSeat,
    gainSeat: null,
    gainedDie: false,
    gainCapped: false,
  );
}

void main() {
  test('the mystery cup holds as many dice as the best-supplied sailor', () {
    final controller = table();
    expect(controller.mysteryDiceCount, 5);
    expect(controller.mysteryDice, hasLength(5));
    // Three seats at five dice plus the cup: the bids see twenty dice.
    expect(controller.totalDice, 20);
  });

  test('without the house rule, the cup is absent', () {
    final controller = table(mystery: false);
    expect(controller.mysteryDiceCount, 0);
    expect(controller.mysteryDice, isEmpty);
    expect(controller.totalDice, 15);
  });

  test('the cup never bids: the turn order keeps its sailors only', () {
    final controller = table();
    expect(controller.players, hasLength(3));
    // A full turn cycle visits the three seats and never stalls.
    final seats = <int>{controller.currentPlayer};
    for (var i = 0; i < 3; i++) {
      final seat = controller.currentPlayer;
      final bid = PerudoRules.defaultRaise(
        previous: controller.currentBid,
        totalDice: controller.totalDice,
        playerSeat: seat,
        palifico: controller.palifico,
      );
      expect(bid, isNotNull);
      expect(controller.seatBid(seat, bid!), isTrue);
      seats.add(controller.currentPlayer);
    }
    expect(seats, hasLength(3));
  });

  test('the cup dice count in a dudo, but the cup can never be the bidder', () {
    final controller = table();
    controller.currentBid = const Bid(quantity: 3, face: 2, playerSeat: 1);
    for (final player in controller.players) {
      player.dice = const <int>[2];
    }
    controller.mysteryDice = const <int>[2, 2];
    controller.currentPlayer = 0;

    expect(controller.callHumanDudo(), isTrue);
    // One matching die per seat, plus the cup: five, not three.
    expect(controller.outcome?.actualCount, 5);
  });

  test('the cup shrinks only when the top count itself drops', () {
    final controller = table(opponents: 1);
    // Two sailors still sit at five: the cup stays at five at the next deal.
    controller.phase = GamePhase.reveal;
    controller.outcome = outcomeOn(controller, loserSeat: 0);
    controller.applyOutcome();
    expect(controller.players[0].diceCount, 4);
    controller.nextRound();
    expect(controller.mysteryDiceCount, 5);

    // The other top sailor drops: now the best count is four.
    controller.beginBidding();
    controller.phase = GamePhase.reveal;
    controller.outcome = outcomeOn(controller, loserSeat: 1);
    controller.applyOutcome();
    controller.nextRound();
    expect(controller.mysteryDiceCount, 4);
    expect(controller.mysteryDice, hasLength(4));
  });

  test('the cup dice re-derive identically from the seed on a mirror', () {
    final host = table(roundSeeds: () => 424242);
    final snapshot = snapshotOf(host);
    final guest = GameController(
      config: const GameConfig(opponentCount: 2, mysteryCupEnabled: true),
      random: Random(99),
      autoPlayBots: false,
      enforceTurnTimeout: false,
      humanSeat: 0,
    );
    guest.applySnapshotPayload(snapshot, mySeat: 0, humanLocal: 0);
    expect(snapshot['mystery'], isTrue);
    expect(guest.mysteryDiceCount, host.mysteryDiceCount);
    expect(guest.mysteryDice, host.mysteryDice);
    expect(guest.mysteryCupEnabled, isTrue);
  });
}
