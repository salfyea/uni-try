"""Satu pintu ke penyedia AI. Pemanggil selalu siap menerima LLMUnavailable dan turun ke
versi berbasis aturan, jadi kunci kosong atau penyedia mati tidak pernah jadi layar error."""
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


def complete_json(system, user, validate, timeout=None):
    """Meminta jawaban JSON lewat endpoint kompatibel OpenAI. `validate` mengembalikan objek
    bersih atau None; keluaran rusak dicoba ulang satu kali."""
    key, model = os.getenv("LLM_API_KEY", ""), os.getenv("LLM_MODEL", "")
    if not key or not model:
        raise LLMUnavailable("LLM_API_KEY atau LLM_MODEL belum diisi")
    url = os.getenv("LLM_BASE_URL", DEFAULT_BASE_URL).rstrip("/") + "/chat/completions"
    timeout = timeout or float(os.getenv("LLM_TIMEOUT_SECONDS", "25"))
    payload = {"model": model, "response_format": {"type": "json_object"},
               "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}]}
    for attempt in range(2):
        started = time.monotonic()
        try:
            raw = _post(url, payload, key, timeout)
            cleaned = validate(json.loads(raw))
        except (urllib.error.URLError, TimeoutError, OSError, KeyError, IndexError, ValueError, TypeError) as error:
            # Hanya metadata yang dicatat; isi prompt dan jawaban pengguna tidak pernah masuk log.
            log.warning("llm attempt %s failed after %.1fs: %s", attempt + 1, time.monotonic() - started, type(error).__name__)
            continue
        log.info("llm attempt %s ok in %.1fs, %s chars", attempt + 1, time.monotonic() - started, len(raw))
        if cleaned is not None:
            return cleaned
    raise LLMUnavailable("keluaran AI tidak valid atau penyedia tidak menjawab")
