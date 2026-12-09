import 'dart:math';

import 'package:dudo/game/logic/perudo_rules.dart';
import 'package:dudo/game/models/bid.dart';
import 'package:dudo/game/models/game_config.dart';
import 'package:dudo/game/state/game_controller.dart';
import 'package:dudo/salon/network_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// A three-seat table dealt to the human at seat 0, no bots, no timers:
/// tests drive every seat by hand.
GameController table({required bool salsa, int seed = 7}) {
  final controller = GameController(
    config: GameConfig(opponentCount: 2, salsaEnabled: salsa),
    random: Random(seed),
    autoPlayBots: false,
    enforceTurnTimeout: false,
    humanSeat: 0,
  );
  controller.beginBidding();
  return controller;
}

Bid raiseFrom(GameController controller, int seat) {
  final bid = PerudoRules.defaultRaise(
    previous: controller.currentBid,
    totalDice: controller.totalDice,
    playerSeat: seat,
    palifico: controller.palifico,
  );
  expect(bid, isNotNull);
  return bid!;
}

void main() {
  test('without salsa, an out-of-turn seat cannot raise', () {
    final controller = table(salsa: false);
    final other = (controller.currentPlayer + 1) % controller.players.length;

    expect(controller.seatBid(other, raiseFrom(controller, other)), isFalse);
    expect(controller.currentBid, isNull);
    expect(controller.currentPlayer, controller.starter);
  });

  test('salsa: any live seat may raise, and the next seat inherits the floor', () {
    final controller = table(salsa: true);
    final opener = controller.currentPlayer;
    final intruder = (opener + 1) % controller.players.length;

    expect(controller.seatBid(intruder, raiseFrom(controller, intruder)), isTrue);
    expect(controller.currentBid?.playerSeat, intruder);
    // The obligation follows the sailor who just spoke.
    expect(controller.currentPlayer, (intruder + 1) % controller.players.length);
  });

  test('salsa: the human may raise out of turn, dudo stays with the floor', () {
    final controller = table(salsa: true);
    controller.currentPlayer = 1;
    controller.currentBid = const Bid(quantity: 2, face: 2, playerSeat: 1);

    expect(controller.isHumanTurn, isFalse);
    expect(controller.canHumanBid, isTrue);
    expect(controller.canHumanChallenge, isFalse);

    final bid = raiseFrom(controller, 0);
    expect(controller.submitHumanBid(bid), isTrue);
    expect(controller.currentBid?.playerSeat, 0);
    expect(controller.currentPlayer, 1);
  });

  test('salsa travels in the snapshot', () {
    final salsa = table(salsa: true);
    final classic = table(salsa: false);

    expect(snapshotOf(salsa)['salsa'], isTrue);
    expect(snapshotOf(classic)['salsa'], isFalse);
  });
}
