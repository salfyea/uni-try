"""Satu pintu ke penyedia AI. Pemanggil selalu siap menerima LLMUnavailable dan turun ke
versi berbasis aturan, jadi kunci kosong atau penyedia mati tidak pernah jadi layar error."""
import http.client
import json
import logging
import os
import time
import urllib.error
import urllib.request

log = logging.getLogger(__name__)
DEFAULT_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/openai/"


class LLMUnavailable(Exception):
    pass


def _post(url, payload, key, timeout):
    request = urllib.request.Request(url, data=json.dumps(payload).encode(), method="POST", headers={
        "Content-Type": "application/json", "Authorization": f"Bearer {key}"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return json.loads(response.read())["choices"][0]["message"]["content"]


def setting(name, default):
    """Angka dari env; nilai rusak memakai bawaan alih-alih membuat 500."""
    try:
        return float(os.getenv(name, default))
    except ValueError:
        return float(default)


def complete_json(system, user, validate, timeout=None):
    """Meminta jawaban JSON lewat endpoint kompatibel OpenAI dalam satu tenggat total. `validate`
    mengembalikan objek bersih atau None; hanya keluaran rusak yang dicoba ulang, bukan timeout."""
    key, model = os.getenv("LLM_API_KEY", ""), os.getenv("LLM_MODEL", "")
    if not key or not model:
        raise LLMUnavailable("LLM_API_KEY atau LLM_MODEL belum diisi")
    url = os.getenv("LLM_BASE_URL", DEFAULT_BASE_URL).rstrip("/") + "/chat/completions"
    deadline = time.monotonic() + (timeout or setting("LLM_TIMEOUT_SECONDS", "12"))
    payload = {"model": model, "response_format": {"type": "json_object"},
               "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}]}
    for attempt in range(2):
        remaining = deadline - time.monotonic()
        if remaining < 1:
            break
        started = time.monotonic()
        try:
            raw = _post(url, payload, key, remaining)
        except (urllib.error.URLError, TimeoutError, OSError, http.client.HTTPException, KeyError, IndexError,
                ValueError, TypeError) as error:
            # Hanya metadata yang dicatat; isi prompt dan jawaban pengguna tidak pernah masuk log.
            log.warning("llm call failed after %.1fs: %s", time.monotonic() - started, type(error).__name__)
            break
        try:
            cleaned = validate(json.loads(raw))
        except (ValueError, TypeError) as error:
            log.warning("llm attempt %s invalid output: %s", attempt + 1, type(error).__name__)
            continue
        log.info("llm attempt %s ok in %.1fs, %s chars", attempt + 1, time.monotonic() - started, len(raw))
        if cleaned is not None:
            return cleaned
    raise LLMUnavailable("keluaran AI tidak valid atau penyedia tidak menjawab")
