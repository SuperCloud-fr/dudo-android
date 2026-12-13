import 'dart:convert';
import 'dart:typed_data';

/// Écriture ZIP minimale « stored », sans dépendance : suffisante pour
/// livrer les captures au Finder, à unzip ou à Play Console. Même format
/// que le studio iOS (`ScreenshotZip.swift`).
class ScreenshotZip {
  const ScreenshotZip._();

  static Uint8List make(
    List<MapEntry<String, Uint8List>> entries, {
    DateTime? date,
  }) {
    final sorted = List<MapEntry<String, Uint8List>>.of(entries)
      ..sort((a, b) => a.key.compareTo(b.key));
    final now = date ?? DateTime.now();
    final dosTime = (9 << 11) | (41 << 5);
    final dosDate = ((now.year - 1980) << 9) | (now.month << 5) | now.day;

    final out = BytesBuilder(copy: false);
    final central = BytesBuilder(copy: false);

    for (final entry in sorted) {
      final name = utf8.encode(entry.key);
      final data = entry.value;
      final crc = _crc32(data);
      final offset = out.length;

      _u32(out, 0x04034b50);
      _u16(out, 20);
      _u16(out, 0x0800); // noms UTF-8
      _u16(out, 0); // stored
      _u16(out, dosTime);
      _u16(out, dosDate);
      _u32(out, crc);
      _u32(out, data.length);
      _u32(out, data.length);
      _u16(out, name.length);
      _u16(out, 0);
      out.add(name);
      out.add(data);

      _u32(central, 0x02014b50);
      _u16(central, 20);
      _u16(central, 20);
      _u16(central, 0x0800);
      _u16(central, 0);
      _u16(central, dosTime);
      _u16(central, dosDate);
      _u32(central, crc);
      _u32(central, data.length);
      _u32(central, data.length);
      _u16(central, name.length);
      _u16(central, 0);
      _u16(central, 0);
      _u16(central, 0);
      _u16(central, 0);
      _u32(central, 0);
      _u32(central, offset);
      central.add(name);
    }

    final centralBytes = central.takeBytes();
    final centralOffset = out.length;
    out.add(centralBytes);

    _u32(out, 0x06054b50);
    _u16(out, 0);
    _u16(out, 0);
    _u16(out, sorted.length);
    _u16(out, sorted.length);
    _u32(out, centralBytes.length);
    _u32(out, centralOffset);
    _u16(out, 0);
    return out.takeBytes();
  }

  static void _u16(BytesBuilder out, int value) {
    final data = ByteData(2)..setUint16(0, value & 0xFFFF, Endian.little);
    out.add(data.buffer.asUint8List());
  }

  static void _u32(BytesBuilder out, int value) {
    final data = ByteData(4)..setUint32(0, value & 0xFFFFFFFF, Endian.little);
    out.add(data.buffer.asUint8List());
  }

  static final List<int> _table = List<int>.generate(256, (index) {
    var value = index;
    for (var bit = 0; bit < 8; bit++) {
      value = (value & 1) == 1 ? 0xEDB88320 ^ (value >> 1) : value >> 1;
    }
    return value;
  });

  static int _crc32(Uint8List data) {
    var crc = 0xFFFFFFFF;
    for (final byte in data) {
      crc = _table[(crc ^ byte) & 0xFF] ^ (crc >> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
