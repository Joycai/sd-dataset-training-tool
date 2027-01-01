import 'dart:convert';
import 'dart:io';

import 'package:dataset_training_tool/services/json_file_dialogs.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const name = 'dataset_tool_settings.json';
  const contents = '{"title":"设置与词典 🎨"}';
  late Directory root;
  late File destination;
  String? panelResult;

  setUp(() {
    final previous = FilePickerPlatform.instance;
    final platform = debugDefaultTargetPlatformOverride;
    final picker = FilePickerDarwin();
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    FilePickerPlatform.instance = picker;
    root = Directory.systemTemp.createTempSync('json-export-');
    destination = File(p.join(root.path, '自选 备份.json'));
    panelResult = destination.path;
    // Only replace NSSavePanel. The Darwin plugin still writes the real file.
    messenger.setMockMethodCallHandler(picker.methodChannel, (call) async {
      expect(call.method, 'save');
      expect(call.arguments['fileName'], name);
      expect(call.arguments['fileType'], 'application/json');
      return panelResult;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(picker.methodChannel, null);
      FilePickerPlatform.instance = previous;
      debugDefaultTargetPlatformOverride = platform;
      root.deleteSync(recursive: true);
    });
  });

  test('macOS JSON export writes UTF-8 to the chosen path', () async {
    expect(
      await saveJson(fileName: name, contents: contents),
      destination.path,
    );
    expect(destination.readAsBytesSync(), utf8.encode(contents));
  });

  test('cancelled export leaves the previous backup untouched', () async {
    destination.writeAsStringSync('previous');
    panelResult = null;
    expect(await saveJson(fileName: name, contents: contents), isNull);
    expect(destination.readAsStringSync(), 'previous');
    expect(root.listSync(), hasLength(1));
  });

  test('a failed write propagates to the export dialog', () async {
    panelResult = root.path;
    await expectLater(
      saveJson(fileName: name, contents: contents),
      throwsA(isA<FileSystemException>()),
    );
  });
}
