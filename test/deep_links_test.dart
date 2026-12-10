import 'package:dudo/core/deep_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
}
