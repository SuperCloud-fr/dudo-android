import 'package:dudo/game/models/table_event.dart';
import 'package:dudo/screens/game/tutorial_coach.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la découverte explique les étapes dans l’ordre, une seule fois', () {
    final coach = TutorialCoach();

    expect(
      coach.next(
        phase: GamePhase.peek,
        peekLifted: false,
        canBeginBidding: true,
        palifico: false,
      ),
      TutorialTip.welcome,
    );

    expect(
      coach.next(
        phase: GamePhase.peek,
        peekLifted: false,
        canBeginBidding: true,
        palifico: false,
      ),
      TutorialTip.peek,
    );

    // La carte d'annonce attend que la main soit levée.
    expect(
      coach.next(
        phase: GamePhase.peek,
        peekLifted: false,
        canBeginBidding: true,
        palifico: false,
      ),
      isNull,
    );

    expect(
      coach.next(
        phase: GamePhase.peek,
        peekLifted: true,
        canBeginBidding: true,
        palifico: false,
      ),
      TutorialTip.bid,
    );

    expect(
      coach.next(
        phase: GamePhase.peek,
        peekLifted: true,
        canBeginBidding: true,
        palifico: false,
      ),
      isNull,
    );

    // La carte des trois choix ne part qu'à la première action.
    expect(coach.takeTurn(), isTrue);
    expect(coach.takeTurn(), isFalse);
  });

  test('le palifico passe avant l’ouverture des annonces', () {
    final coach = TutorialCoach();
    coach.next(
      phase: GamePhase.peek,
      peekLifted: false,
      canBeginBidding: true,
      palifico: false,
    );
    coach.next(
      phase: GamePhase.peek,
      peekLifted: false,
      canBeginBidding: true,
      palifico: false,
    );

    expect(
      coach.next(
        phase: GamePhase.peek,
        peekLifted: true,
        canBeginBidding: true,
        palifico: true,
      ),
      TutorialTip.palifico,
    );
  });
}
