import 'dart:typed_data';

import 'package:dudo/debug/screenshot_zip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ZIP stored : signature, répertoire central et nombre d’entrées', () {
    final zip = ScreenshotZip.make(
      [
        MapEntry('fr/home.png', Uint8List.fromList(List.filled(10, 1))),
        MapEntry('en/home.png', Uint8List.fromList(List.filled(20, 2))),
      ],
      date: DateTime(2026, 12, 13),
    );

    expect(zip.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
    final eocd = zip.length - 22;
    expect(zip.sublist(eocd, eocd + 4), [0x50, 0x4B, 0x05, 0x06]);
    expect(zip[eocd + 8] | (zip[eocd + 9] << 8), 2);
    expect(zip[eocd + 10] | (zip[eocd + 11] << 8), 2);

    // Le premier nom local est « en/home.png » (ordre alphabétique).
    final nameLength = zip[26] | (zip[27] << 8);
    final name = String.fromCharCodes(zip.sublist(30, 30 + nameLength));
    expect(name, 'en/home.png');
  });
}
