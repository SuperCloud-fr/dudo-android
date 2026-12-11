import 'package:dudo/core/deep_links.dart';
import 'package:dudo/salon/salon_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reconnaît les liens dudo:// et les liens web', () {
    expect(DeepLinks.parseSalonCode('dudo://join/ABC123'), 'ABC123');
    expect(DeepLinks.parseSalonCode('dudo://abc123'), 'ABC123');
    expect(DeepLinks.parseSalonCode('dudo://join?code=XYZ234'), 'XYZ234');
    expect(
      DeepLinks.parseSalonCode('https://dudo.supercloud.fr/join/abc123'),
      'ABC123',
    );
  });

  test('refuse les liens étrangers ou les codes invalides', () {
    expect(
      DeepLinks.parseSalonCode('https://example.com/join/ABC123'),
      isNull,
    );
    expect(DeepLinks.parseSalonCode('autre://ABC123'), isNull);
    expect(DeepLinks.parseSalonCode('dudo://ABC12'), isNull);
    expect(DeepLinks.parseSalonCode('dudo://join/ABC-12'), isNull);
    expect(DeepLinks.parseSalonCode(null), isNull);
  });

  test('le partage du salon contient le lien /join/CODE', () async {
    final session = LocalSalonSession();
    await session.createSalon('Mousse', 2);

    expect(
      session.joinLink,
      'https://dudo.supercloud.fr/join/${session.code}',
    );
    expect(SalonSession.alphabet.contains(session.code[0]), isTrue);
  });

  testWidgets('reçoit un lien à chaud par le canal natif', (tester) async {
    final codes = <String>[];
    DeepLinks.listen(codes.add);

    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'dudo/links',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('link', 'dudo://join/XYZ234'),
      ),
      (_) {},
    );

    expect(codes, ['XYZ234']);
  });
}
