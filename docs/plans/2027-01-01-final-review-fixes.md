# Final review fixes

Preserve the four earlier rounds and work on the current shared branch.

## Scope and order

1. Protect unreadable subtitles against explicit and automatic saves (F-01).
   Prevent manual writes and history replay from racing AI batch edits (F-02).
2. Publish WD models and labels together, validate predictions, and avoid
   destructive writes on ambiguous empty responses (F-03). Isolate provider
   credentials across origins (F-04).
3. Keep indexes consistent after a rejected scan (F-05), reserve enough output
   for grouping tool calls (F-06), and preserve translation drafts during
   asynchronous dictionary updates (F-07).
4. Align the server testing guide with the CI dependencies (F-08).

## Implementation and regression coverage

- F-01 distinguishes a failed read from a retryable write. The editor blocks
  edits and saves of an unreadable placeholder until a successful reload.
- F-02 holds the shared TagOps writer while an AI run mutates files and
  records its undo entry. The read-only recognition path remains separate.
- F-03 verifies WD label names, output dimensions and finite scores. The
  HTTP tests interrupt label download, retry the same model, and distinguish
  invalid output from a successful prediction filtered by threshold. A
  real-file Flutter regression checks both old and updated server responses.
- F-04 clears credentials when changing origin. Tests cover presets, URL
  edits and same-origin paths with simulated requests.
- F-05 queues completed file writes during a scan and publishes them against
  the surviving caption paths on success or rejection.
- F-06 estimates the size of structured output before scheduling a group
  request. Tests include a positive but insufficient remaining budget.
- F-07 reconciles persisted fields individually to preserve unsaved drafts.
- F-08 documents the same four pinned test packages as the server workflow.

## Validation and status

Python 3.11.16, Pillow 11.3.0, Flask 3.1.3, Flask-RESTful 0.3.10 and
dataclasses-json 0.6.7. All 27 backend tests, byte compilation, Ruff and model
metadata checks passed. Tests exercised real HTTP serialization with simulated
model dependencies. No live inference, model download or GPU was required.

Flutter 3.50.3 and Dart 3.14.3. Dependency resolution passed. Localization
regeneration matched the snapshot of the two edited ARBs and three generated
Dart files. Those five intended changes remain visible in the working tree.
Formatting checked 254 files with no changes. Analysis and layer checks passed,
as did the tracked and untracked file checks.

Complete. The full Flutter suite ran with ten workers and passed 1,148 tests.
One case-only rename test requires a case-insensitive filesystem and was
skipped. This round added 15 Flutter tests and 3 backend tests.
