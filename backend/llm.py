"""Satu pintu ke penyedia AI. Pemanggil selalu siap menerima LLMUnavailable dan turun ke
versi berbasis aturan, jadi kunci kosong atau penyedia mati tidak pernah jadi layar error."""
import http.client
import json
import logging
import math
import os
import time
import urllib.error
import urllib.request

log = logging.getLogger(__name__)
DEFAULT_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/openai/"
DEFAULT_MODEL = "gemini-3.5-flash-lite"


class LLMUnavailable(Exception):
    pass


def _post(url, payload, key, timeout):
    request = urllib.request.Request(url, data=json.dumps(payload).encode(), method="POST", headers={
        "Content-Type": "application/json", "Authorization": f"Bearer {key}"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        reply = json.loads(response.read(262145))
        return reply["choices"][0]["message"]["content"], reply.get("usage") or {}


def setting(name, default):
    """Angka dari env; nilai rusak memakai bawaan alih-alih membuat 500."""
    try:
        value = float(os.getenv(name, default))
        return value if math.isfinite(value) and value >= 0 else float(default)
    except ValueError:
        return float(default)


def base_url():
    return (os.getenv("LLM_BASE_URL") or DEFAULT_BASE_URL).rstrip("/")


def credentials():
    """Kunci dan model. Di endpoint bawaan (Google), GEMINI_API_KEY saja sudah cukup; ke penyedia
    lain kunci Gemini tidak pernah ikut terkirim."""
    key, model = os.getenv("LLM_API_KEY", ""), os.getenv("LLM_MODEL", "")
    if base_url() == DEFAULT_BASE_URL.rstrip("/"):
        key, model = key or os.getenv("GEMINI_API_KEY", ""), model or DEFAULT_MODEL
    return key, model


def complete_json(system, user, validate, timeout=None, reserve=None, record=None):
    """Meminta jawaban JSON lewat endpoint kompatibel OpenAI dalam satu tenggat total. `validate`
    mengembalikan objek bersih atau None; hanya keluaran rusak yang dicoba ulang, bukan timeout."""
    key, model = credentials()
    if not key or not model:
        raise LLMUnavailable("kunci atau model AI belum diisi")
    url = base_url() + "/chat/completions"
    deadline = time.monotonic() + (timeout or setting("LLM_TIMEOUT_SECONDS", "12"))
    payload = {"model": model, "response_format": {"type": "json_object"},
               "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}]}
    for attempt in range(2):
        remaining = deadline - time.monotonic()
        if remaining < 1:
            break
        if reserve is not None:
            reserve()
        started = time.monotonic()
        try:
            reply = _post(url, payload, key, remaining)
            raw, usage = reply if isinstance(reply, tuple) else (reply, {})
            if record is not None:
                record(model, usage, time.monotonic() - started)
            if time.monotonic() > deadline:
                raise TimeoutError()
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
