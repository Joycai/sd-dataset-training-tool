# Review follow-up and HTTP integration coverage

Keep the P1, P2 and module refactor changes in the shared branch. Preserve the
existing file formats, user actions and HTTP contracts.

## Scope

1. R-01 and R-02 come first. Prevent stale editor saves from contaminating a
   newly scanned index. Bind manual tag operations to their original targets
   and preserve undo for completed writes.
2. R-03 and R-04 cover failed subdirectory navigation and interrupted batch
   status. Verify scope, selection, retry and partial progress.
3. R-05 and R-07 cover rapid model edits and invalidating stale connection
   feedback. R-06 keeps usable suggestions when group requests hit a limit.
4. R-08 preserves gallery filters after failed deletions.
5. Exercise real HTTP decoding and serialization with stub inference for
   model parameters, image interrogation and translation.

## Implementation

- R-01 stages the incoming index until the editor can switch. Saves only
  update the matching caption target. R-03 restores the previous scope and
  selection together if saving fails.
- R-02 captures the caption extension, format and scan generation before
  flushing. The store rechecks the target before its atomic rename. Partial
  edits stay undoable using recorded paths. Only active captions enter the
  index. R-08 keeps a filter when the delete failed or changed nothing.
- R-04 distinguishes interrupted and cancelled runs from success, including
  background runs reopened after a scan.
- R-05 and R-07 invalidate stale model measurements and connection feedback.
  R-06 splits oversized batches and reports tags that cannot fit individually
  without discarding usable results.
- HTTP tests use the Flask client, real request and response serialization,
  and fake model inference. The server workflow installs the web and
  serialization packages needed by those tests.

## Validation and status

Flutter 3.50.3 and Dart 3.14.3. Dependency resolution passed. Regeneration
matched a byte-for-byte snapshot of the two edited ARBs and three generated
Dart files. Those five intended files remain modified relative to HEAD.
Formatting checked 253 files with no changes. Analysis and layer checks
reported no issues. The backend passed 24 tests on Python 3.11.16, including
three HTTP contracts, plus compilation, Ruff and model metadata checks.

Complete. The full Flutter suite ran with all ten logical processors on this
Mac. Both runs passed 1,133 tests, including the 17 new cases. One test for
a case-only extension rename requires a case-insensitive filesystem and was
skipped. The final machine report confirmed that the oversized-tag dialog
test ran successfully. Tracked and untracked file checks passed.
