import 'dart:convert';
import 'dart:io';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/delegates.dart';
import '../services/preview_image_save.dart';

class ImagePreviewWindow extends StatefulWidget {
  final Locale locale;
  final WindowController windowController;
  final Map<String, dynamic> args;

  const ImagePreviewWindow({
    super.key,
    required this.locale,
    required this.windowController,
    required this.args,
  });

  @override
  State<ImagePreviewWindow> createState() => _ImagePreviewWindowState();
}

class _ImagePreviewWindowState extends State<ImagePreviewWindow> {
  late List<String> _imagePaths;
  late int _currentIndex;
  final TransformationController _transformationController =
      TransformationController();

  @override
  void initState() {
    super.initState();
    _imagePaths = List<String>.from(widget.args['imagePaths']);
    _currentIndex = widget.args['currentIndex'];

    widget.windowController.setWindowMethodHandler((call) async {
      if (call.method == 'update_image') {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        final args = jsonDecode(call.arguments) as Map<String, dynamic>;
        setState(() {
          _imagePaths = List<String>.from(args['imagePaths']);
          _currentIndex = args['currentIndex'];
          _resetZoom();
        });
      }
      return '';
    });
  }

  void _changeImage(int newIndex) {
    if (newIndex >= 0 && newIndex < _imagePaths.length) {
      setState(() {
        _currentIndex = newIndex;
        _resetZoom();
      });
    }
  }

  void _resetZoom() {
    _transformationController.value = Matrix4.identity();
  }

  Future<void> _saveImage(BuildContext context) async {
    if (_imagePaths.isEmpty) return;
    try {
      await savePreviewImage(_imagePaths[_currentIndex]);
    } catch (error) {
      debugPrint('Image save failed: $error');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.saveFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_imagePaths.isEmpty) {
      return const MaterialApp(home: Scaffold(backgroundColor: Colors.black));
    }
    final currentImagePath = _imagePaths[_currentIndex];
    final imageFile = File(currentImagePath);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: widget.locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
                    onPressed: _currentIndex > 0
                        ? () => _changeImage(_currentIndex - 1)
                        : null,
                  ),
                  Expanded(
                    child: InteractiveViewer(
                      transformationController: _transformationController,
                      minScale: 0.1,
                      maxScale: 4.0,
                      // Keeps the previous frame up while the next decodes,
                      // so stepping through images doesn't flash to black.
                      child: Image.file(
                        imageFile,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white,
                    ),
                    onPressed: _currentIndex < _imagePaths.length - 1
                        ? () => _changeImage(_currentIndex + 1)
                        : null,
                  ),
                ],
              ),
            ),
            // FIX: Use withAlpha instead of withOpacity
            Container(
              color: Colors.black.withAlpha(128), // 0.5 opacity
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.zoom_out_map, color: Colors.white),
                    tooltip: 'Fit to Screen',
                    onPressed: _resetZoom,
                  ),
                  const SizedBox(width: 20),
                  Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.download, color: Colors.white),
                      tooltip: AppLocalizations.of(context)!.save,
                      onPressed: () => _saveImage(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
