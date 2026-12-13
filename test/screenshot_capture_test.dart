import 'dart:io';
import 'dart:ui' as ui;

import 'package:dudo/debug/screenshot_scenes.dart';
import 'package:dudo/debug/screenshot_zip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Passe de captures Play sans émulateur : le studio rend les vrais
/// écrans dans le moteur Flutter du test, avec les polices de l'app, et
/// écrit un PNG 1080 × 1920 par écran + un ZIP.
///
/// `flutter test test/screenshot_capture_test.dart`
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);
  setUp(() {
    // Le gobelet s'abonne aux accéléromètres : pas de plugin en test.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/user_accel'),
      (call) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
      (call) async => null,
    );
  });

  testWidgets('captures Play FR/EN', (tester) async {
    await tester.binding.setSurfaceSize(
      const Size(screenshotWidth, screenshotHeight),
    );
    tester.view.devicePixelRatio = 1;
    addTearDown(() async {
      tester.view.resetDevicePixelRatio();
      await tester.binding.setSurfaceSize(null);
    });

    final root = Directory('build/store-captures');
    final entries = <MapEntry<String, Uint8List>>[];

    for (final language in const ['fr', 'en']) {
      for (final shot in ScreenshotShot.values) {
        final key = GlobalKey();
        await tester.pumpWidget(
          buildScreenshotFrame(
            shot: shot,
            language: language,
            boundaryKey: key,
            runKey: '$language-${shot.name}',
          ),
        );
        await tester.pump();
        await tester.pump(Duration(milliseconds: shot.settleMs));

        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        late Uint8List bytes;
        await tester.runAsync(() async {
          final image = await boundary.toImage(
            pixelRatio: screenshotPixelRatio,
          );
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          bytes = data!.buffer.asUint8List();
        });

        final file = File('${root.path}/$language/${shot.fileName}.png')
          ..createSync(recursive: true);
        file.writeAsBytesSync(bytes);
        entries.add(MapEntry('$language/${shot.fileName}.png', bytes));

        // Démonte l'écran : les contrôleurs annulent leurs timers.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    }

    final zip = ScreenshotZip.make(entries);
    File('${root.path}/dudo-android-captures.zip')
        .writeAsBytesSync(zip, flush: true);
    expect(entries, hasLength(ScreenshotShot.values.length * 2));
  });
}

Future<void> _loadFonts() async {
  await _load('Cinzel', ['assets/fonts/Cinzel-Variable.ttf']);
  await _load('Alkatra', ['assets/fonts/Alkatra-Variable.ttf']);
  await _load('AlegreyaSans', [
    'assets/fonts/AlegreyaSans-Regular.ttf',
    'assets/fonts/AlegreyaSans-Italic.ttf',
    'assets/fonts/AlegreyaSans-Medium.ttf',
    'assets/fonts/AlegreyaSans-Bold.ttf',
    'assets/fonts/AlegreyaSans-BoldItalic.ttf',
  ]);
  // Icônes Material : sans elle, les boutons et la barre d'état sortent
  // en carrés vides dans les tests.
  await _load('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
}

Future<void> _load(String family, List<String> assets) async {
  final loader = FontLoader(family);
  for (final asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}
