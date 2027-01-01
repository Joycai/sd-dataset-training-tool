import '../models/tag_group.dart';

/// Panel-local selection. Explicit picks survive search and folding, while
/// Shift only traverses tags that still have a visible chip.
class LibrarySelection {
  final Set<String> selected = {};
  String? _anchor;

  /// Layout reports the clipped tail after build. Read it at Shift-click
  /// time so resizing the panel does not leave a stale selection range.
  final Map<String, int> _clipped = {};
  Map<String, List<String>> _openSections = const {};

  List<String> get _visibleOrder => [
    for (final MapEntry(key: id, value: tags) in _openSections.entries)
      ...tags.take((tags.length - (_clipped[id] ?? 0)).clamp(0, tags.length)),
  ];

  void updateSections(
    List<(TagGroup?, List<String>)> sections, {
    required bool Function(String) isCollapsed,
  }) {
    _openSections = {
      for (final (group, tags) in sections)
        if (tags.isNotEmpty && !isCollapsed(group?.id ?? kUngroupedSectionId))
          group?.id ?? kUngroupedSectionId: tags,
    };
    _clipped.removeWhere((id, _) => !_openSections.containsKey(id));
  }

  void reportHidden(String id, int hidden) {
    if (_openSections.containsKey(id)) _clipped[id] = hidden;
  }

  void resetLayout() {
    _clipped.clear();
    _openSections = const {};
  }

  void clear() {
    selected.clear();
    _anchor = null;
  }

  void toggle(String tag, {required bool shift}) {
    if (shift && _anchor != null && _anchor != tag) {
      final order = _visibleOrder;
      final from = order.indexOf(_anchor!);
      final to = order.indexOf(tag);
      if (from >= 0 && to >= 0) {
        final lo = from < to ? from : to;
        final hi = from < to ? to : from;
        // A range extends the selection rather than replacing it: picking
        // two runs out of two groups is the common case.
        selected.addAll(order.sublist(lo, hi + 1));
        return;
      }
    }
    if (!selected.remove(tag)) selected.add(tag);
    _anchor = tag;
  }
}
