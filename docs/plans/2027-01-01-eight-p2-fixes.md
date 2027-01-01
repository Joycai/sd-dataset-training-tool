# Eight P2 fixes

Build on the five P1 fixes in this branch. Keep the Flutter layers, existing
provider configuration and the backend API contract.

## Scope and regression cases

- [x] Bound AI tag grouping by the model's detected output and available
  context. Retain reasoning headroom for models without a known output cap.
- [x] Verify the P1 batch guard covers the character-sheet threshold lookup.
  Test cancellation, duplicate starts, waiting for idle and restarting.
- [x] Keep raw tag probabilities and use an inclusive threshold across Python
  and Dart. Test scores just below, at and just above the cutoff.
- [x] Place JoyCaption weights and inputs on the same selected device.
- [x] Evict other models when enabling serialized VRAM on the active model.
- [x] Preserve edits while waiting for a provider's model list. Clear stale
  limits after changing the endpoint or wire model.
- [x] Close the tag dictionary during pending single and batch requests safely.
- [x] Exclude collapsed groups and clipped tags from Shift selection. Recheck
  after switching tabs and changing the available width.

## Validation and status

Flutter 3.50.3 and Dart 3.14.3 verified.
Dependency resolution and localization generation passed with no locale changes.

The P1 changes already move the threshold lookup inside the active batch.
An isolated run against cc9e850 reproduced the missing running state. The new
test also verifies that cancellation prevents inference and writes, that
waiting for idle works and that another run succeeds. Grouping now uses the
detected output cap and estimates prompt and tool cost per batch. The chat
budget still gets reasoning headroom when the model allows it.

All 67 focused model, grouping and batch tests passed. All 19 backend tests,
Ruff, compileall and metadata checks passed. GPU and model loading tests used
simulated dependencies. Explicit server settings that keep models resident
still take precedence over unloading and retain model tracking.

All eight items complete. The final Flutter run passed 1,096 tests. The
case-only extension rename test skipped on this filesystem. Formatting
(218 files), analysis, layer validation and diff checks were clean.
