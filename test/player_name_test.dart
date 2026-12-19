import 'package:dudo/core/player_name.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PlayerNameStore.save('');
  });

  test('nettoie, limite à 14 caractères et retombe sur le nom par défaut', () async {
    await PlayerNameStore.save('  Clem  ');
    expect(PlayerNameStore.name, 'Clem');
    expect(PlayerNameStore.displayName('Toi'), 'Clem');

    await PlayerNameStore.save('ABCDEFGHIJKLMNOP');
    expect(PlayerNameStore.name, 'ABCDEFGHIJKLMN');

    await PlayerNameStore.save('   ');
    expect(PlayerNameStore.name, isEmpty);
    expect(PlayerNameStore.displayName('You'), 'You');
  });

  test('restaure le nom enregistré', () async {
    SharedPreferences.setMockInitialValues({'dudo.pirateName': 'Barbe-Noire'});
    await PlayerNameStore.restore();
    expect(PlayerNameStore.name, 'Barbe-Noire');
  });
}
