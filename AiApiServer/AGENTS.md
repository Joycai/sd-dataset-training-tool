# AiApiServer instructions

Dataset Toolkit uses this optional Flask backend for tagging, captioning,
background removal and translation. Read [setup](README.md), the
[HTTP contract](API.md) and the [environment guide](https://github.com/Joycai/sd-dataset-training-tool/blob/main/docs/ENVIRONMENT_GUIDE.md).
Use an isolated Python 3.12 environment for inference. Keep code compatible
with the Python 3.11 test environment.

- `models.py` defines model catalogs and picker metadata. Load `$update-models`
  for additions, removals or metadata changes. Keep paired names/thresholds
  and removal/resolution lists aligned. Prefer marking a model legacy when
  saved client configurations may still reference it.
- Preserve the contracts consumed by the Flutter client. Update [test.http](test.http)
  and [API.md](API.md) with any endpoint change. The HTTP contract suite
  replays the examples through Flask with stub inference. Keep them usable
  on the default loopback address without credentials or local file paths.
- From the repository root, run the checks in
  [server.yml](https://github.com/Joycai/sd-dataset-training-tool/blob/main/.github/workflows/server.yml) in a clean Python 3.11 environment.
  [requirements-test.txt](requirements-test.txt) supplies Pillow, Flask,
  Flask-RESTful and dataclasses-json. Use an installed Ruff or the pipx command below.

  ```bash
  python -m pip install -r AiApiServer/requirements-test.txt
  python -m compileall -q AiApiServer
  pipx run ruff check AiApiServer
  python -m unittest discover -s AiApiServer/tests -p 'test_*.py'
  ```

- Also run the local model metadata check. This is separate from the server workflow.

  ```bash
  python .agents/skills/update-models/scripts/check_metadata.py
  ```

- Follow [repository instructions](https://github.com/Joycai/sd-dataset-training-tool/blob/main/AGENTS.md) for Flutter changes and run
  affected client tests when changing the API. Report real model loading or
  inference separately. Passing the HTTP suite requires no model weights or GPU.
