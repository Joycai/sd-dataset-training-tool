import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../state/dictionary_browser.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/panel_widgets.dart';

class DictionaryToolbar extends StatelessWidget {
  const DictionaryToolbar({
    super.key,
    required this.controller,
    required this.onQueryChanged,
    required this.selected,
    required this.onFilter,
    required this.customCount,
    required this.datasetOnly,
    required this.onToggle,
    required this.onNewTag,
    required this.onFetch,
    required this.fetching,
  });
  final TextEditingController controller;
  final ValueChanged<String> onQueryChanged;
  final DictionaryFilter selected;
  final ValueChanged<DictionaryFilter> onFilter;
  final int customCount;
  final bool datasetOnly;
  final VoidCallback? onToggle;
  final VoidCallback onNewTag;
  final VoidCallback onFetch;
  final bool fetching;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: semantic.line)),
      ),
      child: _ToolbarStrip(
        search: PanelSearchField(
          hint: l10n.dictSearchHint,
          controller: controller,
          padding: EdgeInsets.zero,
          onChanged: onQueryChanged,
        ),
        entries: _toolbarEntries(l10n),
        overflowTooltip: l10n.moreActionsTooltip,
      ),
    );
  }

  /// Everything on the toolbar's right-hand side, in the order it should be
  /// given up when the window is too narrow to hold it all.
  ///
  /// The filter group leads because it steers the list; the two actions trail
  /// because each is reachable another way (the fetch pane also opens from a
  /// tag's context menu, and adding a tag is not a per-second act).
  List<_ToolbarStripEntry> _toolbarEntries(AppLocalizations l10n) => [
    _ToolbarStripEntry.segments([
      for (final (filter, label) in <(DictionaryFilter, String)>[
        (DictionaryFilter.all, l10n.dictFilterAll),
        (DictionaryFilter.untranslated, l10n.dictUntranslated),
        (DictionaryFilter.custom, l10n.dictFilterCustom(customCount)),
      ])
        _ToolbarStripSegment(
          label: label,
          selected: selected == filter,
          onTap: () => onFilter(filter),
        ),
    ]),
    // Hidden rather than disabled when there is no dataset behind the dialog:
    // a switch that cannot be moved is a puzzle, and from settings there is
    // nothing for it to narrow to.
    if (onToggle != null)
      _ToolbarStripEntry.toggle(
        label: l10n.dictDatasetOnly,
        value: datasetOnly,
        onTap: onToggle!,
      ),
    _ToolbarStripEntry.action(
      icon: Icons.add,
      label: l10n.dictNewTagAction,
      accent: true,
      onTap: onNewTag,
    ),
    _ToolbarStripEntry.action(
      icon: Icons.cloud_download_outlined,
      label: l10n.dictFetchSourceName,
      busy: fetching,
      onTap: onFetch,
    ),
  ];
}

// Measured once per label: the strip re-measures its whole row on every
// rebuild of the dialog (each debounced keystroke), and the answers never
// change while the app's font and locale stand still. Keyed on the style
// inputs so a font/locale switch measures fresh instead of lying.
final Map<String, double> _labelWidthCache = {};

/// Width of [label] as this toolbar will draw it.
///
/// Always measured at the *selected* weight, whatever the segment's current
/// state: a control that grew by two pixels every time it was clicked would
/// nudge its neighbours on every click.
double _labelWidth(BuildContext context, String label) {
  final style = DefaultTextStyle.of(context).style.merge(
    const TextStyle(fontSize: AppText.secondary, fontWeight: FontWeight.w600),
  );
  final direction = Directionality.of(context);
  final cacheKey = '${style.fontFamily}|${style.fontSize}|$direction|$label';
  final cached = _labelWidthCache[cacheKey];
  if (cached != null) return cached;
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: direction,
    maxLines: 1,
  )..layout();
  return _labelWidthCache[cacheKey] = painter.width;
}

/// One choice inside the filter group.
class _ToolbarStripSegment {
  const _ToolbarStripSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 11px of padding a side around the label.
  double width(BuildContext context) => _labelWidth(context, label) + 22;
}

/// What shape a toolbar control takes.
enum _ToolbarKind { segments, toggle, action }

/// One control on the toolbar's right-hand side.
class _ToolbarStripEntry {
  const _ToolbarStripEntry.segments(this.segments)
    : kind = _ToolbarKind.segments,
      icon = null,
      label = '',
      value = false,
      accent = false,
      busy = false,
      onTap = null;

  const _ToolbarStripEntry.toggle({
    required this.label,
    required this.value,
    required VoidCallback this.onTap,
  }) : kind = _ToolbarKind.toggle,
       segments = const [],
       icon = null,
       accent = false,
       busy = false;

  const _ToolbarStripEntry.action({
    required IconData this.icon,
    required this.label,
    required VoidCallback this.onTap,
    this.accent = false,
    this.busy = false,
  }) : kind = _ToolbarKind.action,
       segments = const [],
       value = false;

  final _ToolbarKind kind;

  /// Non-empty for the filter group, which moves as one: half a segmented
  /// control is not a control.
  final List<_ToolbarStripSegment> segments;

  final IconData? icon;
  final String label;

  /// The switch's state, for [_ToolbarKind.toggle].
  final bool value;

  final bool accent;
  final bool busy;
  final VoidCallback? onTap;

  /// What this control will measure once built, so the strip can decide what
  /// fits before building anything. An action adds a 13px icon and its 6px
  /// gap to 11px of padding and a 1px border a side; the toggle a 28px switch
  /// and its gap; the group the 2px inset of its slot.
  double width(BuildContext context) => switch (kind) {
    _ToolbarKind.segments =>
      segments.fold(0.0, (sum, s) => sum + s.width(context)) + 4,
    _ToolbarKind.toggle => _labelWidth(context, label) + 52,
    _ToolbarKind.action => _labelWidth(context, label) + 43,
  };
}

/// The toolbar band: a search field that takes the slack, and as many controls
/// beside it as the window can hold.
///
/// One row, always — the previous `Wrap` grew a second line on a narrow window
/// and took the search field's vertical centre with it. What no longer fits
/// moves into an overflow menu instead, so the band keeps one baseline at
/// every width.
class _ToolbarStrip extends StatelessWidget {
  const _ToolbarStrip({
    required this.search,
    required this.entries,
    required this.overflowTooltip,
  });

  final Widget search;
  final List<_ToolbarStripEntry> entries;
  final String overflowTooltip;

  /// The search field is never squeezed below this; past it the controls give
  /// way instead, because a two-character search box is not a search box.
  static const double _searchMin = 190;
  static const double _gap = 6;
  static const double _searchGap = 10;
  static const double _overflowWidth = 32;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final widths = [for (final entry in entries) entry.width(context)];
      final budget = constraints.maxWidth - _searchMin - _searchGap;

      double widthFor(int count, {required bool withOverflow}) {
        var width = count == 0
            ? 0.0
            : widths.take(count).fold(0.0, (a, b) => a + b) +
                  _gap * (count - 1);
        if (withOverflow) width += (count == 0 ? 0 : _gap) + _overflowWidth;
        return width;
      }

      var visible = entries.length;
      if (widthFor(visible, withOverflow: false) > budget) {
        // Drop from the end — the list order is the give-up order — until what
        // is left plus the overflow button fits.
        visible = entries.length - 1;
        while (visible > 0 && widthFor(visible, withOverflow: true) > budget) {
          visible--;
        }
      }

      return Row(
        children: [
          Expanded(child: search),
          const SizedBox(width: _searchGap),
          for (final (index, entry) in entries.take(visible).indexed) ...[
            if (index > 0) const SizedBox(width: _gap),
            _ToolbarEntryView(entry: entry),
          ],
          if (visible < entries.length) ...[
            if (visible > 0) const SizedBox(width: _gap),
            _ToolbarOverflowButton(
              entries: entries.sublist(visible),
              tooltip: overflowTooltip,
            ),
          ],
        ],
      );
    },
  );
}

/// Renders one [_ToolbarStripEntry] in its own shape.
class _ToolbarEntryView extends StatelessWidget {
  const _ToolbarEntryView({required this.entry});

  final _ToolbarStripEntry entry;

  @override
  Widget build(BuildContext context) => switch (entry.kind) {
    _ToolbarKind.segments => _FilterSegments(segments: entry.segments),
    _ToolbarKind.toggle => _ToolbarToggle(
      label: entry.label,
      value: entry.value,
      onTap: entry.onTap!,
    ),
    _ToolbarKind.action => _ToolbarButton(
      icon: entry.icon!,
      label: entry.label,
      accent: entry.accent,
      busy: entry.busy,
      onTap: entry.onTap!,
    ),
  };
}

/// A label and a switch in one hairline pill: a standing constraint on the
/// list, not a view of it, which is why it sits outside the segmented group
/// rather than becoming a fourth segment.
class _ToolbarToggle extends StatelessWidget {
  const _ToolbarToggle({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semantic;
    final tint = value ? scheme.primary : semantic.muted;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 4, 5, 4),
          decoration: BoxDecoration(
            border: Border.all(
              color: value ? tint.withValues(alpha: 0.5) : semantic.line,
            ),
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppText.secondary, color: tint),
                ),
              ),
              const SizedBox(width: 6),
              // Hand-drawn rather than a Material Switch: the smallest that
              // widget goes is 32px tall with its tap padding, half again the
              // height of this band.
              AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOut,
                width: 28,
                height: 16,
                decoration: BoxDecoration(
                  color: value ? scheme.primary : semantic.line,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOut,
                  alignment: value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value ? scheme.onPrimary : semantic.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The filter group: one recessed slot holding the four views of the list,
/// with the active one raised out of it.
///
/// A segmented control rather than four pills, because these are four states
/// of one thing — exactly one is always active — and pills say "toggles" to a
/// reader. Not [SegmentedControl]: that one is equal-width, which is what
/// makes its sliding thumb cheap, and here the labels carry counts and run
/// from "All" to "Untranslated". Each segment is instead pinned to its own
/// measured width so the group never resizes as the selection moves.
class _FilterSegments extends StatelessWidget {
  const _FilterSegments({required this.segments});

  final List<_ToolbarStripSegment> segments;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final segment in segments)
            _FilterSegment(segment: segment, width: segment.width(context)),
        ],
      ),
    );
  }
}

class _FilterSegment extends StatelessWidget {
  const _FilterSegment({required this.segment, required this.width});

  final _ToolbarStripSegment segment;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semantic;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: segment.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOut,
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: segment.selected ? semantic.raised : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          child: Text(
            segment.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: AppText.secondary,
              fontWeight: segment.selected ? FontWeight.w600 : FontWeight.w400,
              color: segment.selected ? scheme.onSurface : semantic.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// What did not fit, in the app's own popup surface rather than Material's
/// default one.
class _ToolbarOverflowButton extends StatelessWidget {
  const _ToolbarOverflowButton({required this.entries, required this.tooltip});

  final List<_ToolbarStripEntry> entries;
  final String tooltip;

  /// The hidden controls flattened into menu rows: the filter group expands
  /// into one row per segment, since a segmented control cannot be drawn in a
  /// popup menu but its choices still have to be reachable.
  List<VoidCallback> _actions() => [
    for (final entry in entries)
      if (entry.kind == _ToolbarKind.segments)
        for (final segment in entry.segments) segment.onTap
      else
        entry.onTap!,
  ];

  Future<void> _show(BuildContext context) async {
    final scheme = Theme.of(context).colorScheme;
    final box = context.findRenderObject()! as RenderBox;
    var index = 0;
    final items = <PopupMenuEntry<int>>[];
    for (final entry in entries) {
      switch (entry.kind) {
        case _ToolbarKind.segments:
          for (final segment in entry.segments) {
            items.add(
              panelMenuItem(
                context: context,
                value: index++,
                icon: segment.selected
                    ? Icons.check
                    : Icons.filter_list_outlined,
                label: segment.label,
                color: segment.selected ? scheme.primary : null,
              ),
            );
          }
        case _ToolbarKind.toggle:
          items.add(
            panelMenuItem(
              context: context,
              value: index++,
              icon: entry.value
                  ? Icons.check_box_outlined
                  : Icons.check_box_outline_blank,
              label: entry.label,
              color: entry.value ? scheme.primary : null,
            ),
          );
        case _ToolbarKind.action:
          items.add(
            panelMenuItem(
              context: context,
              value: index++,
              icon: entry.icon!,
              label: entry.label,
              color: entry.accent ? scheme.primary : null,
            ),
          );
      }
    }
    final picked = await showPanelContextMenu<int>(
      context: context,
      position: box.localToGlobal(Offset(0, box.size.height + 4)),
      items: items,
    );
    if (picked != null && context.mounted) _actions()[picked]();
  }

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    // A narrowing hidden in the menu has to say so from the outside, or the
    // strip reads as if nothing were filtering the list.
    final flagged = entries.any(
      (e) => switch (e.kind) {
        _ToolbarKind.segments => !e.segments.first.selected,
        _ToolbarKind.toggle => e.value,
        _ToolbarKind.action => false,
      },
    );
    final tint = flagged
        ? Theme.of(context).colorScheme.primary
        : semantic.muted;
    return Tooltip(
      message: tooltip,
      child: Builder(
        builder: (buttonContext) => MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _show(buttonContext),
            child: Container(
              width: _ToolbarStrip._overflowWidth,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(
                  color: flagged ? tint.withValues(alpha: 0.5) : semantic.line,
                ),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(Icons.more_horiz, size: 15, color: tint),
            ),
          ),
        ),
      ),
    );
  }
}

/// The toolbar's own button size: bigger than the compact row actions, quieter than a
/// [FilledButton], because neither of the two actions up there is the one the
/// user came for.
class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final tint = accent ? scheme.primary : semantic.muted;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: accent ? tint.withValues(alpha: 0.5) : semantic.line,
            ),
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: tint,
                  ),
                )
              else
                Icon(icon, size: 13, color: tint),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppText.secondary, color: tint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
