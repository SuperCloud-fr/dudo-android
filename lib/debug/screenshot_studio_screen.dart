import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_colors.dart';
import 'screenshot_scenes.dart';
import 'screenshot_zip.dart';

/// Studio de captures (DEBUG) : rend les vrais écrans Android dans un
/// canvas 1080 × 1920 (360 × 640 en 3×), en français et en anglais,
/// puis exporte un ZIP partageable. Aucun émulateur : tout se passe sur
/// l'appareil. Même principe que le studio iOS.
class ScreenshotStudioScreen extends StatefulWidget {
  const ScreenshotStudioScreen({super.key});

  @override
  State<ScreenshotStudioScreen> createState() => _ScreenshotStudioScreenState();
}

class _ScreenshotStudioScreenState extends State<ScreenshotStudioScreen> {
  final Set<String> _languages = {'fr', 'en'};
  final Set<ScreenshotShot> _shots = ScreenshotShot.values.toSet();

  bool _generating = false;
  String _progress = '';
  String? _error;
  Widget? _preview;
  GlobalKey _boundaryKey = GlobalKey();
  int _run = 0;

  /// Mode automatique (CI/émulateur) : ouvrir directement le studio dans
  /// une build `--dart-define=DUDO_CAPTURE=true`, générer, sans feuille de
  /// partage. Le ZIP reste dans le cache de l'app.
  static const bool _auto = bool.fromEnvironment('DUDO_CAPTURE');

  bool get _canGenerate =>
      !_generating && _languages.isNotEmpty && _shots.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _generate(share: false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.parchment,
        title: const Text('Studio de captures'),
      ),
      body: _generating
          ? _generatingBody()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Text(
                  'Rend les écrans réels en 1080 × 1920 (3×), en FR et EN, '
                  'puis partage un ZIP. Page de debug uniquement.',
                  style: TextStyle(color: AppColors.parchmentMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                _section('Langues'),
                for (final code in const ['fr', 'en'])
                  SwitchListTile(
                    value: _languages.contains(code),
                    title: Text(code == 'fr' ? 'Français' : 'English'),
                    onChanged: (on) => setState(() {
                      on ? _languages.add(code) : _languages.remove(code);
                    }),
                  ),
                _section('Écrans'),
                for (final shot in ScreenshotShot.values)
                  SwitchListTile(
                    value: _shots.contains(shot),
                    title: Text(shot.title),
                    onChanged: (on) => setState(() {
                      on ? _shots.add(shot) : _shots.remove(shot);
                    }),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _canGenerate ? _generate : null,
                  child: const Text('Générer les captures'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: AppColors.blood, fontSize: 12),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _generatingBody() {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_preview != null)
          Center(
            child: FittedBox(
              child: _preview!,
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 24,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _progress,
                style: TextStyle(
                  color: AppColors.parchment,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: AppColors.brassDim,
          fontSize: 11,
          letterSpacing: 2,
        ),
      ),
    );
  }

  // MARK: - Génération

  Future<void> _generate({bool share = true}) async {
    setState(() {
      _generating = true;
      _error = null;
      _progress = '';
    });
    final entries = <MapEntry<String, Uint8List>>[];
    try {
      final languages = const ['fr', 'en'].where(_languages.contains);
      final shots = ScreenshotShot.values.where(_shots.contains);
      final total = languages.length * shots.length;
      var done = 0;

      for (final language in languages) {
        for (final shot in shots) {
          done++;
          final key = GlobalKey();
          _run++;
          setState(() {
            _progress = '$language · ${shot.fileName} · $done/$total';
            _boundaryKey = key;
            _preview = buildScreenshotFrame(
              shot: shot,
              language: language,
              boundaryKey: key,
              runKey: '$_run',
            );
          });
          await WidgetsBinding.instance.endOfFrame;
          await Future<void>.delayed(Duration(milliseconds: shot.settleMs));
          await WidgetsBinding.instance.endOfFrame;

          final bytes = await _capture();
          entries.add(MapEntry('$language/${shot.fileName}.png', bytes));
        }
      }

      final zip = ScreenshotZip.make(entries);
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '')
          .replaceAll('-', '')
          .split('.')
          .first;
      final file = File('${Directory.systemTemp.path}/dudo-captures-$stamp.zip');
      await file.writeAsBytes(zip, flush: true);
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: 'Captures Dudo (${entries.length})',
          ),
        );
      } else {
        _progress = 'ZIP : ${file.path}';
      }
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
          _preview = null;
          _progress = '';
        });
      }
    }
  }

  Future<Uint8List> _capture() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) throw StateError('Aperçu non rendu.');
    final image = await boundary.toImage(pixelRatio: screenshotPixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw StateError('PNG vide.');
    return data.buffer.asUint8List();
  }
}
