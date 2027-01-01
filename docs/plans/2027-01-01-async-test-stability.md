# Stabilize asynchronous CI tests

## Scope

The Linux Flutter run in PR #141 missed the dictionary batch summary. Seeing
the metadata entry did not guarantee that the last write and the summary
render had finished. Exercise that boundary by deliberately holding the
write and checking the actual completion state.

- Share a bounded real-I/O widget wait for conditions without a completion
  future. Keep simulated gestures and animation time on the widget test clock.
- Review dictionary, workbench, caption and batch tests for fixed waits and
  premature completion. Prefer awaiting the action or observing the result.
- Check coalescing timers and autosave boundaries with controlled time.
- Verify that the backend concurrency test observes actual lock contention
  before it allows prediction to finish.

## Validation

Run focused tests on each change, repeat timing-sensitive cases, then run
the full Flutter and Python CI checks. Include localization, formatting,
analysis, layer checks, Python compilation, Ruff and model metadata checks.
Keep production behavior, dependencies and CI parallelism unchanged.

## Focused results

- Holding the final metadata write reproduced the original early assertion.
  Both dictionary batch cases passed five consecutive runs after waiting for
  completion. The slow-write case also reloads metadata from disk.
- All 11 caption and batch cases passed with shuffle seeds 1, 2, 3 and 4. The
  relay test holds the model response, checks that no edit has been applied,
  then awaits the action and verifies the displayed text.
- Workbench, editor and agent tests passed in shuffled order. They exercise
  the missing-folder check, a real successful scan, the autosave deadline,
  consecutive coalescing windows and cancellation of a pending notification.
- Python 3.11.16 passed compilation, Ruff, model metadata validation and all
  28 backend tests. The device-lock test passed another 100 iterations with
  the second worker waiting on the lock before the first worker continued.

## Final status

Complete. Flutter 3.50.3 and Dart 3.14.3 passed dependency resolution,
localization regeneration, formatting of 256 files, static analysis and
layer checks. Both local ten-worker runs passed 1,170 tests, including the three
new cases. The case-only rename test requires a case-insensitive filesystem
and was skipped. The final run included the timeout handling change. In an
isolated copy, a deliberately stalled response reported the original timeout
without waiting for the progress animation to settle.
