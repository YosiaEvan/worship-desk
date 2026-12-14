import 'package:flutter/material.dart';

import '../theme/theme_manager_dialog.dart';

final audienceContent = ValueNotifier<String>('');
final audienceReference = ValueNotifier<String>('');
final audienceLineStyles = ValueNotifier<List<Map<String, dynamic>>>(const []);
final audienceMode = ValueNotifier<String>('clear');
final audienceTheme = ValueNotifier<Map<String, dynamic>>({
  'fontFamily': '',
  'fontSize': 48.0,
  'fontColor': 'Putih',
  'background': 'Gelap',
  'alignment': 'center',
  'position': 'center',
  'shadow': true,
  'outline': false,
});
final audienceMediaRoot = ValueNotifier<String>('');

class AudienceOutputApp extends StatelessWidget {
  const AudienceOutputApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'WorshipDesk Audience Output',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const _AudiencePage(),
      );
}

class _AudiencePage extends StatelessWidget {
  const _AudiencePage();

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, dynamic>>(
        valueListenable: audienceTheme,
        builder: (context, theme, _) => Scaffold(
          backgroundColor: themeBackground(theme['background']),
          body: ValueListenableBuilder<String>(
            valueListenable: audienceMode,
            builder: (context, mode, _) {
              switch (mode) {
                case 'black':
                  return const ColoredBox(color: Colors.black);
                case 'clear':
                  return PresentationBackground(
                      background: theme['background'],
                      mediaRoot: audienceMediaRoot.value);
                case 'logo':
                  return const ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.church, color: Colors.white, size: 96),
                          SizedBox(height: 20),
                          Text(
                            'WorshipDesk',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 52,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                default:
                  return PresentationBackground(
                    background: theme['background'],
                    mediaRoot: audienceMediaRoot.value,
                    child: ValueListenableBuilder<String>(
                      valueListenable: audienceContent,
                      builder: (context, content, _) =>
                          ValueListenableBuilder<List<Map<String, dynamic>>>(
                        valueListenable: audienceLineStyles,
                        builder: (context, lineStyles, _) =>
                            ValueListenableBuilder<String>(
                          valueListenable: audienceReference,
                          builder: (context, reference, _) => LayoutBuilder(
                            builder: (context, constraints) {
                              final presentationText = content.trim();
                              final textAlign = switch (theme['alignment']) {
                                'left' => TextAlign.left,
                                'right' => TextAlign.right,
                                _ => TextAlign.center,
                              };
                              final textWidth = (constraints.maxWidth - 144)
                                  .clamp(1.0, double.infinity)
                                  .toDouble();
                              final textHeight = (constraints.maxHeight -
                                      144 -
                                      (reference.isNotEmpty ? 56 : 0))
                                  .clamp(1.0, double.infinity)
                                  .toDouble();
                              final fontSize = fitPresentationFontSize(
                                text: presentationText,
                                theme: theme,
                                lineStyles: lineStyles,
                                textAlign: textAlign,
                                preferredFontSize:
                                    (theme['fontSize'] as num).toDouble(),
                                maxWidth: textWidth,
                                maxHeight: textHeight,
                              );
                              return Stack(
                                children: [
                                  Align(
                                    alignment: themePosition(theme['position']),
                                    child: Padding(
                                      padding: const EdgeInsets.all(72),
                                      child: SizedBox(
                                        width: textWidth,
                                        height: textHeight,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: SizedBox(
                                            width: textWidth,
                                            child: presentationText.isEmpty
                                                ? const Text(
                                                    'Materi yang diterima kosong',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 28,
                                                    ),
                                                  )
                                                : StyledPresentationText(
                                                    text: presentationText,
                                                    theme: theme,
                                                    fontSize: fontSize,
                                                    lineStyles: lineStyles,
                                                    textAlign: textAlign,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (reference.isNotEmpty)
                                    Positioned(
                                      right: 48,
                                      bottom: 28,
                                      child: Text(
                                        reference,
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  );
              }
            },
          ),
        ),
      );
}
