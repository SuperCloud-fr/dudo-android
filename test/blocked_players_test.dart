import 'package:dudo/salon/blocked_players.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bloque un joueur sans tenir compte de la casse, puis le débloque', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final blocked = BlockedPlayers.instance;
    await blocked.restore();
    await blocked.unblockAll();

    expect(blocked.isBlocked('Barbe-Noire'), isFalse);

    await blocked.block('Barbe-Noire');
    expect(blocked.isBlocked('barbe-noire'), isTrue);
    expect(blocked.sortedNames, contains('Barbe-Noire'));

    await blocked.block('Barbe-Noire');
    expect(blocked.names.length, 1);

    await blocked.unblock('BARBE-NOIRE');
    expect(blocked.isBlocked('Barbe-Noire'), isFalse);
  });
}
