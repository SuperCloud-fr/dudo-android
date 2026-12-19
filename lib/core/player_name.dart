import 'package:shared_preferences/shared_preferences.dart';

/// Nom de joueur choisi dans les Réglages (facultatif). Le même nom sert
/// en solo contre les pirates IA et préremplit les écrans de création /
/// d'entrée en salon. Vide : l'app retombe sur « Toi » / « You ».
class PlayerNameStore {
  PlayerNameStore._();

  static const String storageKey = 'dudo.pirateName';
  static const int maxLength = 14;

  static String _name = '';

  static String get name => _name;

  static String displayName(String fallback) =>
      _name.isEmpty ? fallback : _name;

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _name = _clean(prefs.getString(storageKey) ?? '');
  }

  static Future<void> save(String raw) async {
    final clean = _clean(raw);
    _name = clean;
    final prefs = await SharedPreferences.getInstance();
    if (clean.isEmpty) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, clean);
    }
  }

  static String _clean(String raw) {
    final trimmed = raw.trim();
    return trimmed.length > maxLength ? trimmed.substring(0, maxLength) : trimmed;
  }
}
