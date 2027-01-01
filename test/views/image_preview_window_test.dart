import 'package:dataset_training_tool/views/image_preview_window.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Window extends Fake implements WindowController {
  @override
  Future<void> setWindowMethodHandler(
    Future<dynamic> Function(MethodCall call)? handler,
  ) async {}
}

class _UnavailableDownloads extends PathProviderPlatform {
  @override
  Future<String?> getDownloadsPath() async => null;
}

void main() {
  for (final (language, message) in [('zh', '保存失败'), ('en', 'Save failed')]) {
    testWidgets('preview reports unavailable Downloads in $language', (
      tester,
    ) async {
      final previous = PathProviderPlatform.instance;
      addTearDown(() => PathProviderPlatform.instance = previous);
      PathProviderPlatform.instance = _UnavailableDownloads();

      await tester.pumpWidget(
        ImagePreviewWindow(
          locale: Locale(language),
          windowController: _Window(),
          args: const {
            'imagePaths': ['assets/icon/icon.png'],
            'currentIndex': 0,
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.download));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    });
  }
}
