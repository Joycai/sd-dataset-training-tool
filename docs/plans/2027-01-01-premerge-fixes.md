# Pre-merge safety and regression fixes

Keep the existing work on this branch. Preserve the public HTTP endpoints,
the layered Flutter architecture, and the existing caption formats.

## Scope

Prioritize the four data and privacy risks.

- M01. Preserve edits saved during a background AI run, including during
  subsequent undo and redo.
- M02. Treat same-stem images sharing a caption consistently in the index
  and operation history.
- M03. Keep provider credentials scoped to their origin when importing
  settings in merge or overwrite mode.
- M04. Bind every image and character-sheet probe to the server selected
  when the batch started.

Then resolve the remaining four review findings.

- M05. Honor the latest caption selection when a scan is still in flight.
- M06. Keep directory, caption type and editor aligned after resetting settings.
- M07. Reject invalid WD probabilities and require a complete, matching
  model response before treating an empty prediction as verified.
- M08. Keep a newer translation draft when an earlier request finishes late.

## Validation

Reproduce each finding in focused regression tests, then run the full Flutter
and backend workflows. Check localization regeneration, formatting, analysis,
layer boundaries, all Flutter tests, Python compilation, Ruff, model metadata
and HTTP contract tests. Use simulated network requests and model weights.

## Status

All eight fixes and regression checks are complete. The batch server stays
fixed until the next run. A malformed response, an unmatched model or an
out-of-range WD probability cannot authorize an empty overwrite. Replaying
history checks the current caption first. A batch skips ambiguous image
targets sharing a sidecar and reports the skips.

The final local workflow used Flutter 3.50.3 and Dart 3.14.3. Dependency
resolution passed. Two ARBs and three generated files are intentionally
modified in the working tree. Regeneration matched the pre-run snapshot
byte for byte. Formatting checked 255 files, analysis found no issues, and
the layer checker reported zero violations. The ten-worker Flutter run
passed 1,167 tests. One case-only rename test requires a case-insensitive
filesystem and was skipped.

Python 3.11.16 passed compilation, Ruff 0.17.8, model metadata validation
and all 28 backend tests. The HTTP tests used real Flask routes with simulated
model dependencies. No GPU, live provider or real model weights were used.
Compared with the preceding round, this adds 19 Flutter tests and one
backend test. Tracked and untracked file checks passed.
