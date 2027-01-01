import 'dart:io';

import 'package:dataset_training_tool/services/preview_image_save.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Downloads extends PathProviderPlatform {
  _Downloads(this.directory);
  final Directory directory;

  @override
  Future<String> getDownloadsPath() async => directory.path;
}

void main() {
  late Directory root;
  late File source;
  late File destination;
  const name = '样本 1.v2.PNG';
  const bytes = [137, 80, 78, 71, 0, 255];

  setUp(() {
    root = Directory.systemTemp.createTempSync('preview-');
    final downloads = Directory(p.join(root.path, 'Downloads'))..createSync();
    final previous = PathProviderPlatform.instance;
    addTearDown(() {
      PathProviderPlatform.instance = previous;
      root.deleteSync(recursive: true);
    });
    PathProviderPlatform.instance = _Downloads(downloads);
    source = File(p.join(root.path, name))..writeAsBytesSync(bytes);
    destination = File(p.join(downloads.path, name));
  });

  test('copies the exact basename and bytes to Downloads', () async {
    await savePreviewImage(source.path);
    expect(destination.readAsBytesSync(), bytes);
    expect(source.readAsBytesSync(), bytes);
  });

  test('replaces a longer previous download without trailing bytes', () async {
    destination.writeAsBytesSync(List.filled(100, 1));
    await savePreviewImage(source.path);
    expect(destination.readAsBytesSync(), bytes);
  });

  test('a missing source leaves the existing download intact', () async {
    destination.writeAsStringSync('previous');
    source.deleteSync();
    await expectLater(
      savePreviewImage(source.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(destination.readAsStringSync(), 'previous');
  });

  test('an image already in Downloads is not copied onto itself', () async {
    destination.writeAsBytesSync(bytes);
    await savePreviewImage(destination.path);
    expect(destination.readAsBytesSync(), bytes);
  });

  test(
    'a symlink to the download does not overwrite its own source',
    () async {
      destination.writeAsBytesSync(bytes);
      source.deleteSync();
      Link(source.path).createSync(destination.path);
      await savePreviewImage(source.path);
      expect(destination.readAsBytesSync(), bytes);
    },
    skip: Platform.isWindows
        ? 'Creating symlinks requires special privileges'
        : false,
  );
}
