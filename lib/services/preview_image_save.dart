import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Copies the previewed image to Downloads under its original name.
Future<void> savePreviewImage(String path) async {
  final directory = await getDownloadsDirectory();
  if (directory == null) {
    throw const FileSystemException('Downloads directory is unavailable');
  }
  final name = p.basename(path);
  final source = File(path);
  final destination = File(p.join(directory.path, name));
  // Copying onto the same file can truncate the original. Account for
  // aliases (including case-insensitive paths) as well as exact matches.
  if (await destination.exists() &&
      await FileSystemEntity.identical(
        await source.resolveSymbolicLinks(),
        await destination.resolveSymbolicLinks(),
      )) {
    return;
  }
  await FileSaver.instance.saveFile(name: name, file: source);
}
