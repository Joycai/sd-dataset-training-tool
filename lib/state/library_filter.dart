import '../models/tag_group.dart';
import '../utils/tag_search.dart';
import 'app_state.dart';
import 'dataset_state.dart';
import 'editor_session.dart';

/// The browse-state filter over the library, on the axis of the *current
/// image*: what is already on it, what is not, and what the image carries
/// that the library has never heard of.
enum LibraryStatus { all, used, unused, fresh }

/// A snapshot of one search, shared by group rendering, Shift selection and
/// the filter controls. Counts describe the unfiltered source.
class LibraryFilter {
  final List<(TagGroup?, List<String>)> sections;
  final List<String> newTags;
  final int newCount;
  final int usedCount;
  final int hiddenByDataset;
  final bool narrowed;

  const LibraryFilter._({
    required this.sections,
    required this.newTags,
    required this.newCount,
    required this.usedCount,
    required this.hiddenByDataset,
    required this.narrowed,
  });

  factory LibraryFilter({
    required AppState appState,
    required EditorSession session,
    required List<DatasetTag> datasetTags,
    required String query,
    required LibraryStatus status,
    required bool datasetOnly,
  }) {
    final glosses = appState.tagTranslations;

    final commonTags = appState.commonTags;
    final commonSet = commonTags.toSet();
    final inDataset = {for (final entry in datasetTags) entry.tag};
    final matcher = TagSearchMatcher(query);

    bool statusAllows(String tag) => switch (status) {
      LibraryStatus.all => true,
      LibraryStatus.used => session.hasTag(tag),
      LibraryStatus.unused => !session.hasTag(tag),
      // Library tags are by definition not new; the "new" filter shows the
      // image's unknown tags and nothing else.
      LibraryStatus.fresh => false,
    };
    bool visible(String tag) =>
        statusAllows(tag) &&
        (!datasetOnly || inDataset.contains(tag)) &&
        matcher.matches(tag, glosses.glossFor(tag));

    final allNewTags = session.hasImage
        ? session.tags.where((t) => !commonSet.contains(t)).toList()
        : const <String>[];
    // The search narrows this section too: a filter that left an unrelated
    // block of chips standing would read as "no match, except these". The
    // pill above still counts the whole set, like the other three.
    final newTags = allNewTags
        .where((t) => matcher.matches(t, glosses.glossFor(t)))
        .toList();
    final showNewSection =
        newTags.isNotEmpty &&
        (status == LibraryStatus.all || status == LibraryStatus.fresh);

    // (group, visible tags) sections; ungrouped last. Under any narrowing,
    // empty sections disappear; with none, empty groups stay visible so they
    // can be managed (and take a drop), but an empty ungrouped section is
    // just noise.
    final narrowed =
        !matcher.isEmpty || status != LibraryStatus.all || datasetOnly;
    final sections =
        <(TagGroup?, List<String>)>[
          for (final group in appState.tagGroups)
            (group, group.tags.where(visible).toList()),
          (null, appState.ungroupedTags.where(visible).toList()),
        ].where((s) {
          if (narrowed) return s.$2.isNotEmpty;
          return s.$1 != null || s.$2.isNotEmpty;
        }).toList();

    final hiddenByDataset = datasetOnly
        ? commonTags.where((t) => !inDataset.contains(t)).length
        : 0;

    return LibraryFilter._(
      sections: sections,
      newTags: showNewSection ? newTags : const [],
      newCount: allNewTags.length,
      usedCount: commonTags.where(session.hasTag).length,
      hiddenByDataset: hiddenByDataset,
      narrowed: narrowed,
    );
  }
}
