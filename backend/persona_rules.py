"""Persona berbasis aturan: dipakai saat AI tidak dipakai, gagal, atau kuota habis."""
import json
from functools import cache
from pathlib import Path

DATA = Path(__file__).with_name("data") / "persona"
SIGNALS = ("terstruktur", "eksperimen", "kolaboratif", "mandiri", "analitis", "spontan")


@cache
def questions():
    return json.loads((DATA / "questions.json").read_text(encoding="utf-8"))


@cache
def personas():
    return json.loads((DATA / "personas.json").read_text(encoding="utf-8"))


def dominant(signals):
    """Sinyal terbanyak; seri dipecah urutan SIGNALS supaya hasil selalu sama."""
    return max(SIGNALS, key=lambda s: (signals.get(s, 0), -SIGNALS.index(s)))


def fallback(signals, interests, candidates):
    base = next(p for p in personas() if p["signal"] == dominant(signals))
    matches = [{"kind": c["kind"], "ref": c["ref"], "name": c["nama"], "reason": f"Sesuai minatmu di {c['topik']}"}
               for c in candidates[:3]]
    return {**{k: v for k, v in base.items() if k != "signal"},
            "suggested_tags": list(interests)[:3], "matches": matches, "source": "fallback"}
