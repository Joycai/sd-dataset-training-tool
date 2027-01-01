import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/panel_widgets.dart';

/// Fetch danbooru's answer for every listed tag that has none yet, one
/// request at a time.
///
/// The candidate set is whatever the left column is showing, so the search
/// box, the filter segments and the dataset toggle double as the batch's
/// scope controls. Everything already recorded — found or marked missing
/// alike — is skipped, which is what makes the run re-entrant: stopping
/// halfway loses nothing, and the next run picks up where this one left off.
class DictionaryBatchForm extends StatelessWidget {
  const DictionaryBatchForm({
    super.key,
    required this.pending,
    required this.cached,
    required this.marked,
    required this.running,
    required this.finished,
    required this.done,
    required this.total,
    required this.current,
    required this.updated,
    required this.markedMissing,
    required this.failed,
    required this.error,
    required this.onStart,
    required this.onStop,
    required this.onClose,
  });

  /// Tags a run would fetch, in list order — busiest first in the dataset
  /// view, so the most valuable entries land even if the run is stopped.
  final List<String> pending;

  /// Listed tags skipped because they already have a record, and the subset
  /// of those marked "not on danbooru".
  final int cached;
  final int marked;

  final bool running;

  /// A run has ended (completed, stopped, or aborted) and its summary is
  /// what the pane should show.
  final bool finished;

  final int done;
  final int total;
  final String? current;
  final int updated;
  final int markedMissing;
  final int failed;
  final String? error;

  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  l10n.dictBatchTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              PanelIconButton(
                icon: Icons.close,
                tooltip: l10n.close,
                size: 15,
                onPressed: onClose,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.dictBatchDesc,
            style: TextStyle(
              fontSize: AppText.secondary,
              color: scheme.onSurface,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${l10n.dictBatchScopeNote} ${l10n.dictBatchRateNote}',
            style: TextStyle(fontSize: AppText.micro, color: semantic.muted),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border.all(color: semantic.line),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (running) ...[
                  Text(
                    l10n.dictBatchRunning(
                      done < total ? done + 1 : total,
                      total,
                      current ?? '…',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                  const SizedBox(height: 9),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: total == 0 ? null : done / total,
                      minHeight: 3,
                      backgroundColor: semantic.line,
                      color: scheme.primary,
                    ),
                  ),
                ] else if (finished) ...[
                  Text(
                    l10n.dictBatchSummary(updated, markedMissing, failed),
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                  if (error case final message?) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.dictBatchStopped(message),
                      style: TextStyle(
                        fontSize: AppText.micro,
                        color: semantic.warn,
                      ),
                    ),
                  ],
                ] else ...[
                  Text(
                    pending.isEmpty
                        ? l10n.dictBatchNothing
                        : l10n.dictBatchPending(pending.length),
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                  if (cached > 0 || marked > 0) ...[
                    const SizedBox(height: 5),
                    Text(
                      [
                        if (cached - marked > 0)
                          l10n.dictBatchCached(cached - marked),
                        if (marked > 0) l10n.dictBatchMissing(marked),
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: AppText.micro,
                        color: semantic.muted,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Spacer(),
              if (running)
                OutlinedButton(
                  onPressed: onStop,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    l10n.dictBatchStop,
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                )
              else
                FilledButton(
                  onPressed: pending.isEmpty ? null : onStart,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 30),
                  ),
                  child: Text(
                    l10n.dictBatchStart,
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
