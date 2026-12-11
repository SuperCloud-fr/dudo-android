import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Joueurs bloqués localement (UGC) : leurs messages et réactions sont
/// masqués sur ce téléphone, et la liste survit aux relances. Le blocage ne
/// remonte pas au serveur ; c'est le signalement qui sert à la modération.
class BlockedPlayers extends ChangeNotifier {
  BlockedPlayers._();

  static final BlockedPlayers instance = BlockedPlayers._();
  static const String storageKey = 'dudo.blockedPlayers';

  Set<String> _names = <String>{};

  Set<String> get names => Set<String>.unmodifiable(_names);

  bool get isEmpty => _names.isEmpty;

  bool isBlocked(String name) {
    final cleaned = name.trim().toLowerCase();
    return _names.any((blocked) => blocked.toLowerCase() == cleaned);
  }

  List<String> get sortedNames {
    final list = _names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _names = (prefs.getStringList(storageKey) ?? const <String>[]).toSet();
    notifyListeners();
  }

  Future<void> block(String name) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty || isBlocked(cleaned)) return;
    _names.add(cleaned);
    await _persist();
  }

  Future<void> unblock(String name) async {
    final cleaned = name.trim().toLowerCase();
    _names.removeWhere((blocked) => blocked.toLowerCase() == cleaned);
    await _persist();
  }

  Future<void> unblockAll() async {
    _names.clear();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, sortedNames);
    notifyListeners();
  }
}
