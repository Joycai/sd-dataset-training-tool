"""Shared device ownership for tagging, editing, and translation."""

from contextlib import contextmanager
from threading import Lock

from modules import settings


class ModelRuntime:
    """Keep a request's start parameters and inference under one device lock."""

    def __init__(self, catalog):
        self._catalog = catalog
        self._lock = Lock()
        self._started = set()

    def _stop(self, model):
        # Custom hooks still run when built-in unloaders retain their weights.
        model.stop()
        if not settings.current.interrogator_keep_in_memory:
            self._started.discard(model)

    def unload_all(self):
        """Best-effort recovery after OOM, including partially loaded models."""
        with self._lock:
            for registry in (
                self._catalog.INTERROGATOR_MAP,
                self._catalog.EDITOR_MAP,
                self._catalog.TRANSLATOR_MAP,
            ):
                for model in registry.values():
                    for _ in range(3):
                        try:
                            self._stop(model)
                            break
                        except Exception:
                            pass

    @contextmanager
    def _active(self, registry, name, net_params, skip_online, serialize_vram):
        with self._lock:
            model = registry[name]
            if serialize_vram:
                for other in self._started - {model}:
                    self._stop(other)

            # Even a failed start may have allocated weights.
            self._started.add(model)
            model.start(net_params, skip_online=skip_online)
            yield model

    def interrogate_image(self, network_name, data_object, data_type, net_params, skip_online, serialize_vram=False):
        registry = self._catalog.INTERROGATOR_MAP
        with self._active(registry, network_name, net_params, skip_online, serialize_vram) as model:
            return model.predict(data_object, data_type)

    def edit_image(self, network_name, image_obj, net_params, skip_online, serialize_vram=False):
        registry = self._catalog.EDITOR_MAP
        with self._active(registry, network_name, net_params, skip_online, serialize_vram) as model:
            return model.predict(image_obj)

    def translate_text(self, network_name, text, from_lang, to_lang, net_params, skip_online, serialize_vram=False):
        registry = self._catalog.TRANSLATOR_MAP
        with self._active(registry, network_name, net_params, skip_online, serialize_vram) as model:
            return model.translate(text, from_lang, to_lang)
