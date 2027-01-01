# Five P1 fixes

Base commit `cc9e850`. Keep the existing Flutter layers and Python model registry.
Limit changes to the five reviewed failures and their regression tests.

## Scope and acceptance

- [x] Batch tagging. A scan that replaces the caption target must invalidate
  pending writes, including prose. Keep completed edits undoable without
  injecting them into a new index. Test with a scan during inference and I/O.
- [x] Single-image description. A delayed response for image A must not modify
  the active editor for image B. Test stale and current responses.
- [x] Editor saves. A failed flush during navigation must preserve the edits
  and surface the error. Verify that a successful retry allows navigation.
- [x] Florence2. Keep request parameters separate from defaults. Verify that
  an empty request after a custom request and model unload uses the defaults.
- [x] Seed X. Pass cache and offline settings to both loaders. Verify that a
  tokenizer failure leaves initialization retryable.

## Validation

Use Flutter 3.50.3 and its bundled Dart. Run focused regressions, the Python
backend tests with simulated model loaders, and the repository Flutter gate
(pub get, gen-l10n, clean localization status, format, analyze, layer check and
full test suite). Record results and any unavailable checks here.

## Status

All five fixes implemented. Batch writes use a fixed target and scan generation.
Failed editor saves block navigation and batch rewrites. The batch dialog reports
the failed save, and async descriptions check their original editor target.
Florence2, Moondream2, JoyCaption, Qwen25 and Keye resolve parameters per
request. Seed X publishes the model and tokenizer only after both are ready.

Flutter 3.50.3 and Dart 3.14.3 verified. Dependency resolution and localization
generation succeeded with no localization changes. All 44 batch state and dialog
tests passed. All 14 backend tests passed, along with compileall, Ruff and the
metadata check. Model loading was simulated without real weights or GPUs.
The full Flutter run passed 1,082 tests. One case-only rename test skipped
because it requires a case-insensitive filesystem. After additional assertions
for rapid selection changes, all 10 tests in `test/widget_test.dart` passed
again. Formatting (218 files), static analysis and the layer check were clean.
