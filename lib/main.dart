import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/app_paths.dart';
import 'core/providers.dart';
import 'features/audience_output/audience_output_app.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final controller = await WindowController.fromCurrentEngine();
  final Map<String, dynamic> windowArgs = controller.arguments.isEmpty
      ? <String, dynamic>{}
      : jsonDecode(controller.arguments) as Map<String, dynamic>;
  final isAudience = windowArgs['type'] == 'audience';
  const nativeWindowChannel = MethodChannel('worshipdesk/window');

  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
    final options = WindowOptions(
      size: isAudience ? const Size(1280, 720) : const Size(1280, 800),
      minimumSize: isAudience ? const Size(640, 360) : const Size(1024, 640),
      center: !isAudience,
      title: isAudience ? 'WorshipDesk — Audience Output' : 'WorshipDesk',
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      if (isAudience && windowArgs['x'] is num) {
        final targetPosition = Offset(
          (windowArgs['x'] as num).toDouble(),
          (windowArgs['y'] as num).toDouble(),
        );
        final targetSize = Size(
          (windowArgs['width'] as num).toDouble(),
          (windowArgs['height'] as num).toDouble(),
        );
        await windowManager.setPosition(targetPosition);
        await windowManager.setSize(targetSize);
        // Applying size can make Windows re-center the frame. Set the target
        // position again immediately before showing the audience window.
        await windowManager.setPosition(targetPosition);
        final fullscreen =
            await nativeWindowChannel.invokeMethod<bool>('setFullscreen', true);
        if (fullscreen != true) {
          throw StateError('Audience Output gagal masuk fullscreen native.');
        }
        debugPrint(
            'Audience Output: posisi awal ${await windowManager.getPosition()}, '
            'ukuran ${await windowManager.getSize()}');
      }
      await windowManager.show();
      await windowManager.focus();
    });
  }

  if (isAudience) {
    await controller.setWindowMethodHandler((call) async {
      if (call.method == 'toggleFullscreen') {
        return nativeWindowChannel.invokeMethod<bool>('toggleFullscreen');
      }
      if (call.method == 'setDisplay') {
        final display = call.arguments as Map;
        await nativeWindowChannel.invokeMethod<bool>('setFullscreen', false);
        final targetPosition = Offset(
          (display['x'] as num).toDouble(),
          (display['y'] as num).toDouble(),
        );
        final targetSize = Size(
          (display['width'] as num).toDouble(),
          (display['height'] as num).toDouble(),
        );
        await windowManager.setPosition(Offset(
          targetPosition.dx,
          targetPosition.dy,
        ));
        await windowManager.setSize(targetSize);
        await windowManager.setPosition(targetPosition);
        final fullscreen =
            await nativeWindowChannel.invokeMethod<bool>('setFullscreen', true);
        if (fullscreen != true) {
          throw StateError('Audience Output gagal masuk fullscreen native.');
        }
        await windowManager.show();
        await windowManager.focus();
        debugPrint(
            'Audience Output: pindah ke ${await windowManager.getPosition()}, '
            'ukuran ${await windowManager.getSize()}');
        return true;
      }
      if (call.method == 'setLiveContent') {
        final data = call.arguments as Map;
        audienceContent.value = data['text'] as String? ?? '';
        audienceReference.value = data['reference'] as String? ?? '';
        audienceMode.value = data['mode'] as String? ?? 'content';
        audienceLineStyles.value = (data['lineStyles'] as List?)
                ?.map((style) => Map<String, dynamic>.from(style as Map))
                .toList() ??
            [];
        audienceMediaRoot.value = data['mediaRoot'] as String? ?? '';
        if (data['theme'] is Map) {
          audienceTheme.value = Map<String, dynamic>.from(data['theme'] as Map);
        }
        debugPrint(
            'Audience Output: menerima mode=${audienceMode.value}, teks=${jsonEncode(audienceContent.value)}');
        return true;
      }
      throw MissingPluginException(
          'Method window tidak dikenal: ${call.method}');
    });
    runApp(const AudienceOutputApp());
    return;
  }

  // Semua data disimpan lokal; tidak ada koneksi internet yang dibutuhkan.
  final paths = await AppPaths.init();

  runApp(
    ProviderScope(
      overrides: [appPathsProvider.overrideWithValue(paths)],
      child: const WorshipDeskApp(),
    ),
  );
}
