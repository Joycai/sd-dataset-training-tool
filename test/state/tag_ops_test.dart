import 'dart:async';
import 'dart:io';

import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:dataset_training_tool/services/dataset_store.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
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

/// The real store, except that reading or writing the listed caption paths
/// fails the way the disk would.
class _FailingStore extends DatasetStore {
  _FailingStore();

  Future<void> Function()? beforeWrite;
  Future<void> Function()? afterWrite;

  final Set<String> unreadable = {};
  final Set<String> unwritable = {};

  @override
  Future<String?> readCaption(String captionPath) async {
    if (unreadable.contains(captionPath)) {
      throw FileSystemException('read refused', captionPath);
    }
    return super.readCaption(captionPath);
  }

  @override
  Future<void> writeCaption(String captionPath, String text) async {
    if (unwritable.contains(captionPath)) {
      throw FileSystemException('write refused', captionPath);
    }
    await beforeWrite?.call();
    await super.writeCaption(captionPath, text);
    await afterWrite?.call();
  }
}

void main() {
  late Directory tempDir;
  late DatasetState dataset;

  String img(String name) => p.join(tempDir.path, '$name.png');
  String cap(String name) => p.join(tempDir.path, '$name.txt');
  Future<String> readCap(String name) => File(cap(name)).readAsString();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('tag_ops_test_');
    for (final name in ['001', '002', '003']) {
      await File(img(name)).writeAsBytes(_pngBytes);
    }
    await File(cap('001')).writeAsString('a, b, c');
    // Odd spacing on purpose: undo must restore it byte-for-byte.
    await File(cap('002')).writeAsString('b,  c ,d');
    // 003 has no caption file.

    dataset = DatasetState();
    await dataset.scan(
      directoryPath: tempDir.path,
      recursive: false,
      captionExtension: '.txt',
    );
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  group('DatasetState tag index', () {
    test('datasetTags counts and sorts (count desc, then alpha)', () {
      final tags = dataset.datasetTags;
      expect(tags.map((t) => '${t.tag}:${t.count}'), [
        'b:2',
        'c:2',
        'a:1',
        'd:1',
      ]);
    });

    test('tag filter narrows visibleFiles in both directions', () {
      dataset.setTagFilter('a', exclude: false);
      expect(dataset.visibleFiles.map((f) => p.basename(f.path)), ['001.png']);

      // Exclude mode: uncaptioned images count as "without the tag".
      dataset.setTagFilter('a', exclude: true);
      expect(dataset.visibleFiles.map((f) => p.basename(f.path)), [
        '002.png',
        '003.png',
      ]);

      dataset.clearTagFilter();
      expect(dataset.visibleFiles, hasLength(3));
    });

    test('updateCaptionText keeps the index in sync', () {
      dataset.updateCaptionText(img('003'), 'a, e');
      expect(dataset.hasCaption(img('003')), isTrue);
      expect(dataset.tagsOf(img('003')), ['a', 'e']);
      expect(
        dataset.datasetTags.map((t) => '${t.tag}:${t.count}'),
        contains('a:2'),
      );
    });
  });

  group('TagOps', () {
    late TagOps ops;
    late List<Set<String>> changeReports;
    var flushCalls = 0;

    setUp(() {
      changeReports = [];
      flushCalls = 0;
      ops = TagOps(
        dataset: dataset,
        beforeMutate: () async => flushCalls++,
        onCaptionsChanged: changeReports.add,
      );
    });

    test('deleteEverywhere rewrites every file with the tag', () async {
      final result = await ops.deleteEverywhere('b', label: 'delete b');
      expect(result.changed, 2);
      expect(result.failures, isEmpty);
      expect(await readCap('001'), 'a, c');
      expect(await readCap('002'), 'c, d');
      expect(flushCalls, 1);
      expect(changeReports.single, {img('001'), img('002')});
      expect(dataset.datasetTags.map((t) => t.tag), isNot(contains('b')));
      expect(ops.canUndo, isTrue);
      expect(ops.undoLabel, 'delete b');
    });

    test('mergeEverywhere collapses many tags into one, once', () async {
      final result = await ops.mergeEverywhere(['b', 'c'], 'bc', label: 'm');

      expect(result.changed, 2);
      expect(await readCap('001'), 'a, bc');
      expect(await readCap('002'), 'bc, d');
      // One operation, not one per source: a six-way merge must not need six
      // undos to take back.
      expect(ops.undoLabel, 'm');
      await ops.undo();
      expect(await readCap('001'), 'a, b, c');
      expect(ops.canUndo, isFalse);
    });

    test('mergeEverywhere keeps the target where it already was', () async {
      // 001 is "a, b, c": merging c into a must not move a to the end.
      final result = await ops.mergeEverywhere(['c'], 'a', label: 'm');
      expect(result.changed, 2);
      expect(await readCap('001'), 'a, b');
      // 002 had no "a" at all, so the merged tag takes c's own position.
      expect(await readCap('002'), 'b, a, d');
    });

    test('mergeEverywhere skips files without any source tag', () async {
      final result = await ops.mergeEverywhere(['d'], 'dd', label: 'm');
      expect(result.changed, 1);
      expect(await readCap('001'), 'a, b, c');
    });

    test('mergeEverywhere refuses a degenerate merge', () async {
      expect((await ops.mergeEverywhere(['a'], 'a', label: 'm')).changed, 0);
      expect((await ops.mergeEverywhere(['a'], '  ', label: 'm')).changed, 0);
      expect(ops.canUndo, isFalse);
    });

    test('undo restores the exact on-disk text, redo re-applies', () async {
      await ops.deleteEverywhere('b', label: 'delete b');

      await ops.undo();
      expect(await readCap('001'), 'a, b, c');
      expect(await readCap('002'), 'b,  c ,d'); // odd spacing preserved
      expect(dataset.tagsOf(img('002')), ['b', 'c', 'd']);
      expect(ops.canUndo, isFalse);
      expect(ops.canRedo, isTrue);

      await ops.redo();
      expect(await readCap('001'), 'a, c');
      expect(await readCap('002'), 'c, d');
      expect(ops.canUndo, isTrue);
      expect(ops.canRedo, isFalse);
    });

    test('replaceEverywhere replaces in place and de-duplicates', () async {
      // 001 [a, b, c]: c -> [x, b]; b already present, so only x lands.
      final result = await ops.replaceEverywhere(
        'c',
        'x, b',
        label: 'replace c',
      );
      expect(result.changed, 2);
      expect(await readCap('001'), 'a, b, x');
      expect(await readCap('002'), 'b, x, d');
    });

    test('insertBeside inserts before/after and skips existing tags', () async {
      await ops.insertBeside('c', 'q', after: true, label: 'append');
      expect(await readCap('001'), 'a, b, c, q');
      expect(await readCap('002'), 'b, c, q, d');

      await ops.insertBeside('b', 'p, a', after: false, label: 'prepend');
      // 001 already has a: only p lands, directly before b.
      expect(await readCap('001'), 'a, p, b, c, q');
      expect(await readCap('002'), 'p, a, b, c, q, d');
    });

    test(
      'addEverywhere appends by default and creates missing captions',
      () async {
        final result = await ops.addEverywhere('x', label: 'add x');
        expect(result.changed, 3);
        expect(await readCap('001'), 'a, b, c, x');
        expect(await readCap('002'), 'b, c, d, x');
        // 003 had no caption file: it gets created.
        expect(await readCap('003'), 'x');
        expect(dataset.hasCaption(img('003')), isTrue);

        // Undo restores 003 to an empty caption, not a tagged one.
        await ops.undo();
        expect(await readCap('003'), '');
        expect(dataset.hasCaption(img('003')), isFalse);
        expect(await readCap('002'), 'b,  c ,d'); // odd spacing preserved
      },
    );

    test(
      'addEverywhere inserts at the index, clamped, skipping duplicates',
      () async {
        // 001 [a, b, c]: a already present, only x lands at the head.
        final result = await ops.addEverywhere('x, a', index: 0, label: 'add');
        expect(result.changed, 3);
        expect(await readCap('001'), 'x, a, b, c');
        expect(await readCap('002'), 'x, a, b, c, d');
        expect(await readCap('003'), 'x, a');

        // An index beyond the end clamps to append.
        await ops.addEverywhere('z', index: 99, label: 'add z');
        expect(await readCap('001'), 'x, a, b, c, z');
      },
    );

    test('addEverywhere with a file list only touches those files', () async {
      final target = dataset.allFiles
          .where((f) => p.basename(f.path) == '002.png')
          .toList();
      final result = await ops.addEverywhere(
        'x',
        files: target,
        label: 'add x',
      );
      expect(result.changed, 1);
      expect(await readCap('001'), 'a, b, c');
      expect(await readCap('002'), 'b, c, d, x');
      expect(File(cap('003')).existsSync(), isFalse);
    });

    test(
      'addEverywhere with empty or all-duplicate input is a no-op',
      () async {
        expect((await ops.addEverywhere('  ', label: 'noop')).changed, 0);
        // Every file already has its tags — b for 001/002 — but 003 gains it.
        expect((await ops.addEverywhere('b', label: 'add b')).changed, 1);
        expect(await readCap('001'), 'a, b, c');
        expect(await readCap('003'), 'b');
      },
    );

    test('a new operation clears the redo stack', () async {
      await ops.deleteEverywhere('d', label: 'delete d');
      await ops.undo();
      expect(ops.canRedo, isTrue);

      await ops.deleteEverywhere('a', label: 'delete a');
      expect(ops.canRedo, isFalse);
      expect(ops.undoLabel, 'delete a');
    });

    test('semantic no-op touches nothing and records no history', () async {
      // Replacing a tag with itself changes no tag list; 002's odd spacing
      // alone must not count as a change.
      final result = await ops.replaceEverywhere('b', 'b', label: 'noop');
      expect(result.changed, 0);
      expect(await readCap('002'), 'b,  c ,d');
      expect(ops.canUndo, isFalse);
      expect(changeReports, isEmpty);
    });

    // Same trick as the write-tool tests: a directory where the caption file
    // should be makes every write throw, on Windows and POSIX alike, without
    // touching permission bits.
    Future<void> blockCaption(String name) => Directory(cap(name)).create();

    test('a partial undo reports the files it could not write', () async {
      await ops.deleteEverywhere('b', label: 'delete b');
      expect(await readCap('001'), 'a, c');

      await File(cap('001')).delete();
      await blockCaption('001');
      final result = await ops.undo();

      expect(result.failed, 1);
      expect(result.failures.single.captionPath, cap('001'));
      // 002 carried "b" too and was restored.
      expect(result.restored, 1);
      expect(await readCap('002'), 'b,  c ,d');
    });

    test('a partial undo keeps the operation on the undo stack', () async {
      await ops.deleteEverywhere('b', label: 'delete b');
      await File(cap('001')).delete();
      await blockCaption('001');

      final result = await ops.undo();
      expect(result.retryable, isTrue);
      // Not moved across: undoing again retries, redo cannot skip ahead.
      expect(ops.undoLabel, 'delete b');
      expect(ops.canRedo, isFalse);

      // With the path writable again, the retry completes and the operation
      // finally moves to the redo stack.
      await Directory(cap('001')).delete();
      final retry = await ops.undo();
      expect(retry.failed, 0);
      expect(await readCap('001'), 'a, b, c');
      expect(ops.canUndo, isFalse);
      expect(ops.redoLabel, 'delete b');
    });

    test('a fully successful replay still moves across the stacks', () async {
      await ops.deleteEverywhere('b', label: 'delete b');
      final result = await ops.undo();
      expect(result.failed, 0);
      expect(result.restored, 2);
      expect(ops.canUndo, isFalse);
      expect(ops.redoLabel, 'delete b');
    });

    test('clearHistory drops both stacks', () async {
      await ops.deleteEverywhere('a', label: 'delete a');
      await ops.undo();
      ops.clearHistory();
      expect(ops.canUndo, isFalse);
      expect(ops.canRedo, isFalse);
    });
  });

  group('TagOps with a failing store', () {
    late _FailingStore store;
    late TagOps ops;

    setUp(() async {
      store = _FailingStore();
      dataset = DatasetState(store: store);
      await dataset.scan(
        directoryPath: tempDir.path,
        recursive: false,
        captionExtension: '.txt',
      );
      ops = TagOps(dataset: dataset);
    });

    Future<void> switchToJson() => dataset.scan(
      directoryPath: tempDir.path,
      recursive: false,
      captionExtension: '.json',
      captionFormat: CaptionFormat.json,
    );

    test(
      'a rejected scan retains committed partial edits in the old index',
      () async {
        final reports = <Set<String>>[];
        ops.onCaptionsChanged = reports.add;
        store.afterWrite = () async {
          store.afterWrite = null;
          await dataset.scan(
            directoryPath: tempDir.path,
            recursive: false,
            captionExtension: '.json',
            captionFormat: CaptionFormat.json,
            beforeCommit: (_) async => false,
          );
        };
        final result = await ops.addEverywhere('manual', label: 'add');
        expect(result.changed, 1);
        expect(await readCap('001'), 'a, b, c, manual');
        expect(dataset.tagsOf(img('001')), ['a', 'b', 'c', 'manual']);
        expect(reports.single, {img('001')});
      },
    );

    test(
      'undo while a staged scan is rejected restores the active index',
      () async {
        await ops.deleteEverywhere('b', label: 'delete');
        final reports = <Set<String>>[];
        ops.onCaptionsChanged = reports.add;
        final staged = Completer<void>();
        final commit = Completer<bool>();
        final scan = dataset.scan(
          directoryPath: tempDir.path,
          recursive: false,
          captionExtension: '.json',
          captionFormat: CaptionFormat.json,
          beforeCommit: (_) {
            staged.complete();
            return commit.future;
          },
        );
        await staged.future;
        expect((await ops.undo()).restored, 2);
        commit.complete(false);
        expect(await scan, isFalse);
        expect(await readCap('001'), 'a, b, c');
        expect(dataset.tagsOf(img('001')), ['a', 'b', 'c']);
        expect(reports.single, {img('001'), img('002')});
        expect(ops.canRedo, isTrue);
      },
    );

    test('a type switch during flush cannot redirect a deletion', () async {
      final json = File(p.join(tempDir.path, '001.json'));
      const original = '{"caption":"b"}';
      await json.writeAsString(original);
      ops.beforeMutate = switchToJson;
      final result = await ops.deleteEverywhere('b', label: 'delete');
      expect(await json.readAsString(), original);
      expect(await readCap('001'), 'a, b, c');
      expect(result.failed, greaterThan(0));
      expect(ops.canUndo, isFalse);
    });

    test(
      'a rescan before commit stops replacement even on the same type',
      () async {
        store.beforeWrite = () => dataset.scan(
          directoryPath: tempDir.path,
          recursive: false,
          captionExtension: '.txt',
        );
        final result = await ops.replaceEverywhere('b', 'x', label: 'replace');
        expect(await readCap('001'), 'a, b, c');
        expect(await readCap('002'), 'b,  c ,d');
        expect(result.changed, 0);
        expect(result.failed, greaterThan(0));
        expect(ops.canUndo, isFalse);
      },
    );

    test(
      'a partial add stays undoable without touching the new JSON index',
      () async {
        final json = File(p.join(tempDir.path, '002.json'));
        const original = '{"caption":"json"}';
        await json.writeAsString(original);
        final reports = <Set<String>>[];
        ops.onCaptionsChanged = reports.add;
        store.afterWrite = () async {
          store.afterWrite = null;
          await switchToJson();
        };
        final result = await ops.addEverywhere('manual', label: 'add');
        expect(await json.readAsString(), original);
        expect(File(p.join(tempDir.path, '003.json')).existsSync(), isFalse);
        expect(await readCap('001'), 'a, b, c, manual');
        expect(await readCap('002'), 'b,  c ,d');
        expect(result.changed, 1);
        expect(result.failed, greaterThan(0));
        expect(dataset.tagsOf(img('001')), isEmpty);
        expect(dataset.tagsOf(img('002')), ['json']);
        expect(reports, isEmpty);
        expect((await ops.undo()).restored, 1);
        expect(await readCap('001'), 'a, b, c');
        expect(dataset.tagsOf(img('001')), isEmpty);
        expect(reports, isEmpty);
        await dataset.scan(
          directoryPath: tempDir.path,
          recursive: false,
          captionExtension: '.txt',
        );
        expect((await ops.addEverywhere('manual', label: 'retry')).changed, 3);
        expect(await json.readAsString(), original);
      },
    );

    test('a save preflight cannot redirect a single rewrite to JSON', () async {
      ops.beforeMutate = switchToJson;
      final result = await ops.rewriteOne(img('001'), 'manual', label: 'edit');
      expect(result.failed, isTrue);
      expect(await readCap('001'), 'a, b, c');
      expect(File(p.join(tempDir.path, '001.json')).existsSync(), isFalse);
      expect(ops.canUndo, isFalse);
    });

    test(
      'undo keeps original paths but publishes only the final active type',
      () async {
        final json = File(p.join(tempDir.path, '001.json'));
        const original = '{"caption":"json"}';
        await json.writeAsString(original);
        await ops.deleteEverywhere('b', label: 'delete');
        final reports = <Set<String>>[];
        ops.onCaptionsChanged = reports.add;
        var writes = 0;
        store.beforeWrite = () async {
          if (++writes == 2) await switchToJson();
        };
        expect((await ops.undo()).restored, 2);
        expect(await readCap('001'), 'a, b, c');
        expect(await readCap('002'), 'b,  c ,d');
        expect(await json.readAsString(), original);
        expect(dataset.tagsOf(img('001')), ['json']);
        expect(reports, isEmpty);
        expect(ops.canRedo, isTrue);
      },
    );

    test('rewriteOne reports a failed write and records nothing', () async {
      store.unwritable.add(cap('001'));
      final result = await ops.rewriteOne(img('001'), 'x', label: 'edit');
      expect(result.failed, isTrue);
      expect(result.error, startsWith('cannot write "${cap('001')}": '));
      expect(dataset.tagsOf(img('001')), ['a', 'b', 'c']);
      expect(ops.canUndo, isFalse);
      expect(await readCap('001'), 'a, b, c');
    });

    test('rewriteOne reports a failed read without writing', () async {
      store.unreadable.add(cap('001'));
      final result = await ops.rewriteOne(img('001'), 'x', label: 'edit');
      expect(result.error, startsWith('cannot read "${cap('001')}": '));
      expect(await readCap('001'), 'a, b, c');
    });

    test('a batch undoes only the files it managed to write', () async {
      store.unwritable.add(cap('001'));
      store.unreadable.add(cap('003'));
      final result = await ops.addEverywhere('z', label: 'add z');
      expect(result.changed, 1);
      expect(
        result.failures.map((f) => (f.captionPath, f.error.split(':').first)),
        [(cap('001'), 'cannot write'), (cap('003'), 'cannot read')],
      );
      expect(await readCap('001'), 'a, b, c');
      expect(dataset.tagsOf(img('001')), ['a', 'b', 'c']);
      expect(dataset.tagsOf(img('002')), ['b', 'c', 'd', 'z']);

      final undo = await ops.undo();
      expect(undo.restored, 1);
      expect(await readCap('002'), 'b,  c ,d');
    });

    test('undo stack evicts oldest operations past maxHistory', () async {
      final capped = TagOps(dataset: dataset, maxHistory: 2);
      for (var i = 0; i < 4; i++) {
        await capped.rewriteOne(img('001'), 'a$i', label: 'op-$i');
      }
      expect(capped.undoLabel, 'op-3');
      // Only 2 operations remain in the stack; verify after clearing.
      final first = await capped.undo();
      expect(first.failed, 0);
      expect(capped.undoLabel, 'op-2');
      final second = await capped.undo();
      expect(second.failed, 0);
      expect(capped.canUndo, isFalse);
      capped.dispose();
    });
  });
}
