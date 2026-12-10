import 'package:flutter/services.dart';

/// Liens d'invitation d'un salon, côté Android.
///
/// Le partage envoie `https://dudo.supercloud.fr/join/ABC123` ; la page web
/// tente `dudo://join/ABC123`, que cette app intercepte.
class DeepLinks {
  static const MethodChannel _channel = MethodChannel('dudo/links');

  static String? parseSalonCode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return null;

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'dudo' && scheme != 'https') return null;
    if (scheme == 'https' &&
        uri.host.toLowerCase() != 'dudo.supercloud.fr') {
      return null;
    }

    final candidates = <String>[];
    if (scheme == 'dudo' && uri.host.length == 6) {
      candidates.add(uri.host);
    }
    for (final entry in uri.queryParameters.entries) {
      if (entry.key == 'code' || entry.key == 'salon') {
        candidates.add(entry.value);
      }
    }
    candidates.addAll(uri.pathSegments);

    final pattern = RegExp(r'^[A-Z0-9]{6}$');
    for (final candidate in candidates) {
      final code = candidate.trim().toUpperCase();
      if (pattern.hasMatch(code)) return code;
    }
    return null;
  }

  /// Lien qui a lancé l'app (démarrage à froid), consommé une seule fois.
  static Future<String?> initialCode() async {
    try {
      final link = await _channel.invokeMethod<String>('getInitialLink');
      return parseSalonCode(link);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Liens reçus pendant que l'app tourne (onNewIntent).
  static void listen(ValueChanged<String> onCode) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'link' && call.arguments is String) {
        final code = parseSalonCode(call.arguments as String);
        if (code != null) onCode(code);
      }
      return null;
    });
  }
}
