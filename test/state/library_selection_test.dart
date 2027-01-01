import 'package:dataset_training_tool/models/tag_group.dart';
import 'package:dataset_training_tool/state/library_selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const first = TagGroup(
    id: 'first',
    name: 'first',
    color: 0,
    tags: ['a', 'b', 'c'],
  );
  const second = TagGroup(id: 'second', name: 'second', color: 0, tags: ['d']);
  final sections = <(TagGroup?, List<String>)>[
    (first, first.tags),
    (second, second.tags),
    (null, ['e', 'f']),
  ];
  test(
    'reverse range skips folded and clipped tags and keeps explicit picks',
    () {
      final selection = LibrarySelection()
        ..updateSections(sections, isCollapsed: (id) => id == 'second')
        ..reportHidden('first', 1)
        ..toggle('d', shift: false)
        ..toggle('f', shift: false)
        ..toggle('a', shift: true);
      expect(selection.selected, unorderedEquals(['a', 'b', 'd', 'e', 'f']));
      selection.clear();
      selection.toggle('b', shift: true);
      expect(selection.selected, {'b'});
    },
  );

  test(
    'a hidden anchor falls back to an ordinary click and stale layout reports are discarded',
    () {
      final selection = LibrarySelection()
        ..updateSections(sections, isCollapsed: (_) => false)
        ..toggle('a', shift: false)
        ..updateSections(sections, isCollapsed: (id) => id == 'first')
        ..toggle('f', shift: true);
      expect(selection.selected, {'a', 'f'});
      selection.resetLayout();
      selection.reportHidden('first', 2);
      selection.updateSections(sections, isCollapsed: (_) => false);
      selection.toggle('a', shift: true);
      expect(
        selection.selected,
        unorderedEquals(['a', 'b', 'c', 'd', 'e', 'f']),
      );
    },
  );
}
