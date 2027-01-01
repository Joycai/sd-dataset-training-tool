import 'dart:async';
import 'dart:io';

import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:dataset_training_tool/services/dataset_store.dart';
import 'package:dataset_training_tool/state/editor_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// 1x1 transparent PNG.
const _pngBytes = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x62, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

/// The real store, except that every caption write fails.
class _ReadOnlyStore extends DatasetStore {
  const _ReadOnlyStore();

  @override
  Future<void> writeCaption(String captionPath, String text) async =>
      throw FileSystemException('write refused', captionPath);
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dataset_test_');
    for (var i = 1; i <= 3; i++) {
      await File(p.join(tempDir.path, '00$i.png')).writeAsBytes(_pngBytes);
    }
    // 001 tagged, 002 empty caption file (counts as untagged), 003 no file.
    await File(p.join(tempDir.path, '001.txt')).writeAsString('1girl, solo');
    await File(p.join(tempDir.path, '002.txt')).writeAsString('');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test(
    'session loads caption, applies tags, saves and reports status',
    () async {
      final session = EditorSession()..autoSaveEnabled = false;
      final saved = <(String, String)>[];
      session.onSaved = (path, text) => saved.add((path, text));

      final image = File(p.join(tempDir.path, '001.png'));
      await session.load(image, '.txt');
      expect(session.tags, ['1girl', 'solo']);
      expect(session.saveState, SaveState.clean);

      session.applyTag('long hair');
      expect(session.tags, ['1girl', 'solo', 'long hair']);
      expect(session.captionController.text, '1girl, solo, long hair');
      expect(session.saveState, SaveState.dirty);

      session.toggleTag('solo');
      expect(session.tags, ['1girl', 'long hair']);

      session.reorderTag(1, 0);
      expect(session.captionController.text, 'long hair, 1girl');

      await session.save();
      expect(session.saveState, SaveState.saved);
      expect(
        await File(p.join(tempDir.path, '001.txt')).readAsString(),
        'long hair, 1girl',
      );
      expect(saved.single, (image.path, 'long hair, 1girl'));

      session.dispose();
    },
  );

  test('insertion anchor: adds land after it and it rides along', () async {
    final session = EditorSession()..autoSaveEnabled = false;
    await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
    expect(session.tags, ['1girl', 'solo']);
    expect(session.anchorTag, isNull);

    // Anchor on "1girl": adds insert right after it in click order, the
    // anchor riding along onto each newest insert like a text caret.
    session.setAnchorTag('1girl');
    session.applyTag('long hair');
    expect(session.tags, ['1girl', 'long hair', 'solo']);
    expect(session.anchorTag, 'long hair');
    session.addTagsFromInput('smile, blush');
    expect(session.tags, ['1girl', 'long hair', 'smile', 'blush', 'solo']);
    expect(session.anchorTag, 'blush');

    // The anchor is a name: it follows reorders for free.
    session.reorderTag(3, 0); // 'blush' to the front
    expect(session.tags, ['blush', '1girl', 'long hair', 'smile', 'solo']);
    expect(session.anchorTag, 'blush');
    session.applyTag('dress');
    expect(session.tags, [
      'blush',
      'dress',
      '1girl',
      'long hair',
      'smile',
      'solo',
    ]);
    expect(session.anchorTag, 'dress');

    // Renaming the anchored tag keeps the anchor on the successor.
    session.replaceTagAt(1, 'frilled dress');
    expect(session.anchorTag, 'frilled dress');

    // Removing the anchored tag deactivates it (adds append again), but the
    // memory survives for images that still have the tag.
    session.removeTag('frilled dress');
    expect(session.anchorTag, isNull);
    session.applyTag('ribbon');
    expect(session.tags.last, 'ribbon');

    session.dispose();
  });

  test(
    'insertion anchor is remembered by name across image switches',
    () async {
      // A and C have "shared"; B does not.
      await File(
        p.join(tempDir.path, '001.txt'),
      ).writeAsString('shared, alpha');
      await File(p.join(tempDir.path, '002.txt')).writeAsString('beta');
      await File(
        p.join(tempDir.path, '003.txt'),
      ).writeAsString('gamma, shared');

      final session = EditorSession()..autoSaveEnabled = false;
      await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
      session.setAnchorTag('shared');
      expect(session.anchorTag, 'shared');

      // B lacks the tag: anchor lies dormant, adds append at the end.
      await session.load(File(p.join(tempDir.path, '002.png')), '.txt');
      expect(session.anchorTag, isNull);
      session.applyTag('delta');
      expect(session.tags, ['beta', 'delta']);

      // C has it again: the anchor re-activates and inserts after it.
      await session.load(File(p.join(tempDir.path, '003.png')), '.txt');
      expect(session.anchorTag, 'shared');
      session.applyTag('epsilon');
      expect(session.tags, ['gamma', 'shared', 'epsilon']);

      // Unload clears the memory.
      await session.unload();
      await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
      expect(session.anchorTag, isNull);

      session.dispose();
    },
  );

  test('moveAnchor cycles through the tags and the append state', () async {
    final session = EditorSession()..autoSaveEnabled = false;
    await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
    expect(session.tags, ['1girl', 'solo']);

    // Forward: end -> first -> ... -> last -> end.
    session.moveAnchor(1);
    expect(session.anchorTag, '1girl');
    session.moveAnchor(1);
    expect(session.anchorTag, 'solo');
    session.moveAnchor(1);
    expect(session.anchorTag, isNull);

    // Backward: end -> last -> ... -> first -> end.
    session.moveAnchor(-1);
    expect(session.anchorTag, 'solo');
    session.moveAnchor(-1);
    expect(session.anchorTag, '1girl');
    session.moveAnchor(-1);
    expect(session.anchorTag, isNull);

    session.dispose();
  });

  test('saving an emptied caption marks the image untagged', () async {
    final session = EditorSession()..autoSaveEnabled = false;
    final saved = <(String, String)>[];
    session.onSaved = (path, text) => saved.add((path, text));

    final image = File(p.join(tempDir.path, '001.png'));
    await session.load(image, '.txt');
    session.captionController.text = '';
    await session.save();
    expect(saved.single.$2, isEmpty);

    session.dispose();
  });

  test('flush before switching images persists pending edits', () async {
    final session = EditorSession()..autoSaveEnabled = false;

    await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
    session.addTagsFromInput('new tag, another');
    expect(session.saveState, SaveState.dirty);

    // Loading the next image flushes the previous caption to disk.
    await session.load(File(p.join(tempDir.path, '003.png')), '.txt');
    expect(
      await File(p.join(tempDir.path, '001.txt')).readAsString(),
      '1girl, solo, new tag, another',
    );
    expect(session.tags, isEmpty);

    session.dispose();
  });

  test(
    'failed switch and unload retain the original caption until retry',
    () async {
      final session = EditorSession()..autoSaveEnabled = false;
      addTearDown(session.dispose);
      final first = File(p.join(tempDir.path, '003.png'));
      final other = File(p.join(tempDir.path, '001.png'));
      await session.load(first, '.txt');
      final path = session.captionPath;
      // A directory in the file's place makes atomic replacement fail even
      // for privileged test runners. Removing it makes the next attempt succeed.
      final blocker = await Directory(path).create();
      session.applyTag('pending');
      await session.load(other, '.json', format: CaptionFormat.json);
      expect(session.image, first);
      expect(session.format, CaptionFormat.tags);
      expect(session.saveState, SaveState.error);
      await session.unload();
      expect(session.image, first);
      expect(session.captionPath, path);
      expect(session.captionController.text, 'pending');
      expect(session.lastError, isNotEmpty);
      await blocker.delete();
      await session.save();
      await session.load(other, '.txt');
      expect(session.image, other);
      expect(await File(path).readAsString(), 'pending');
      expect(session.captionController.text, '1girl, solo');
    },
  );

  test(
    'a read failure without edits does not trap navigation or rewrite the file',
    () async {
      final session = EditorSession();
      addTearDown(session.dispose);
      final broken = await File(
        p.join(tempDir.path, '001.txt'),
      ).writeAsBytes([0xff]);
      await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
      expect(session.saveState, SaveState.error);
      final other = File(p.join(tempDir.path, '002.png'));
      await session.load(other, '.txt');
      expect(session.image, other);
      expect(await broken.readAsBytes(), [0xff]);
    },
  );

  testWidgets(
    'unreadable captions block manual and automatic writes until reloaded',
    (tester) async {
      final session = EditorSession();
      addTearDown(session.dispose);
      final image = File(p.join(tempDir.path, '001.png'));
      final caption = File(p.join(tempDir.path, '001.txt'));
      await tester.runAsync(() async {
        await caption.writeAsBytes([0xff]);
        await session.load(image, '.txt');
        await session.save();
        expect(await caption.readAsBytes(), [0xff]);
      });
      session.applyTag('unsafe');
      session.captionController.text = 'replacement';
      await tester.pump(EditorSession.autoSaveDelay);
      expect(session.saveState, SaveState.error);
      expect(session.captionController.text, isEmpty);
      await tester.runAsync(() async {
        expect(await session.flush(), isTrue);
        expect(await caption.readAsBytes(), [0xff]);
        await caption.writeAsString('');
        await session.load(image, '.txt');
        session.applyTag('safe');
        await session.save();
        expect(await caption.readAsString(), 'safe');
      });
    },
  );

  test('a failed save keeps the edit and reports the error', () async {
    final session = EditorSession(store: const _ReadOnlyStore())
      ..autoSaveEnabled = false;
    final saved = <String>[];
    session.onSaved = (path, _) => saved.add(path);

    await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
    session.applyTag('smile');
    await session.save();

    expect(session.saveState, SaveState.error);
    expect(session.lastError, contains('write refused'));
    expect(session.captionController.text, '1girl, solo, smile');
    expect(saved, isEmpty);
    expect(
      await File(p.join(tempDir.path, '001.txt')).readAsString(),
      '1girl, solo',
    );
  });

  test(
    'edits arriving during an in-flight save stay dirty and flush',
    () async {
      final gate = _DelayedWriteStore();
      final session = EditorSession(store: gate)..autoSaveEnabled = false;
      final savedTexts = <String>[];
      session.onSaved = (_, text) => savedTexts.add(text);

      await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
      session.applyTag('smile');
      final firstSave = session.save();
      await gate.started.future;

      // User types a new edit while the first write is still in flight.
      session.applyTag('blush');
      expect(session.saveState, SaveState.dirty);

      // Complete the first write; newer edit must NOT be marked saved.
      gate.release.complete();
      await firstSave;

      expect(
        await File(p.join(tempDir.path, '001.txt')).readAsString(),
        '1girl, solo, smile, blush',
      );
      expect(session.saveState, SaveState.saved);
      expect(savedTexts, ['1girl, solo, smile, blush']);

      // Also verify flush() when a second edit arrives after releasing.
      session.dispose();
    },
  );

  test('flush waits for in-flight save and writes newer edit', () async {
    final gate = _DelayedWriteStore();
    final session = EditorSession(store: gate)..autoSaveEnabled = false;

    await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
    session.applyTag('smile');
    final firstSave = session.save();
    await gate.started.future;

    session.applyTag('wink');
    final flushFuture = session.flush();
    gate.release.complete();
    await Future.wait([firstSave, flushFuture]);

    expect(
      await File(p.join(tempDir.path, '001.txt')).readAsString(),
      '1girl, solo, smile, wink',
    );
    expect(session.saveState, SaveState.saved);

    session.dispose();
  });

  test('applyTags adds unique tags in one pass and notifies once', () async {
    final session = EditorSession()..autoSaveEnabled = false;
    await session.load(File(p.join(tempDir.path, '001.png')), '.txt');
    var notifications = 0;
    session.addListener(() => notifications++);

    session.applyTags(['1girl', 'smile', 'blush', 'smile']);

    expect(session.tags, ['1girl', 'solo', 'smile', 'blush']);
    expect(notifications, 1);
    session.dispose();
  });
}

class _DelayedWriteStore extends DatasetStore {
  Completer<void> started = Completer<void>();
  Completer<void> release = Completer<void>();
  bool _gated = true;

  @override
  Future<void> writeCaption(String path, String text) async {
    if (_gated) {
      _gated = false;
      started.complete();
      await release.future;
    }
    await super.writeCaption(path, text);
  }
}
