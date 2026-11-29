"""Peta Jalur berbasis aturan. Kandidat dikumpulkan secara deterministik dari data nyata;
tanggal dan status oprec selalu berasal dari data, tidak pernah dari tulisan AI."""
import json
from collections import Counter
from datetime import datetime, timezone
from functools import cache
from pathlib import Path

from itb_catalog import https_links

STAGE_TITLES = {"now": "Sekarang", "semester": "Semester ini", "year": "Tahun depan"}


@cache
def pathways():
    return json.loads((Path(__file__).with_name("data") / "itb" / "pathways.json").read_text(encoding="utf-8"))


def iso(epoch):
    return datetime.fromtimestamp(epoch, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def focus_topic(stamp_topics, reflections, trials, interests):
    """Topik dengan bukti terbanyak yang punya tangga peran; None bila tidak ada sama sekali."""
    score = Counter()
    for t in stamp_topics:
        score[t] += 2
    for topic, step in reflections:
        if step in ("join", "another_session"):
            score[topic] += 2
    for trial in trials:
        for t in trial.get("tags", []):
            score[t] += 2 if trial.get("rating", 0) >= 4 else 1
    for t in interests:
        score[t] += 1
    known = [p["topic"] for p in pathways()["topics"]]
    ranked = sorted((t for t in score if t in known), key=lambda t: (-score[t], known.index(t)))
    return ranked[0] if ranked else None


def step(key, kind, ref, title, why, when=None, reliability="perlu_konfirmasi", guide_id=None, sources=()):
    return {"key": key, "kind": kind, "ref": ref, "title": title, "why": why, "when": when,
            "reliability": reliability, "guide_id": guide_id, "sources": list(sources), "state": "open"}


def start_here(interests, sessions):
    """Tanpa riwayat: ajakan mencoba dulu, tanpa jalur yang tampak pasti dari data kosong."""
    topic = next((t for t in interests if any(p["topic"] == t for p in pathways()["topics"])), None)
    steps = [step(f"s-{s['id']}", "activity", str(s["activity_id"]), s["title"], [f"Sesuai minatmu: {topic}"],
                  iso(s["starts"]), "terverifikasi") for s in sessions if topic and s["topic"] == topic][:1]
    steps.append(step(f"t-{topic or 'umum'}", "trial", topic or "umum",
                      f"Coba kelas singkat {topic}" if topic else "Coba satu kelas singkat dulu",
                      ["Belum ada riwayat, jadi mulai dari mencoba"], reliability="terverifikasi"))
    return [{"stage": "now", "title": "Mulai dari sini", "steps": steps}]


def build_plan(*, stamp_topics, reflections, trials, interests, persona, sessions, oprec, catalog):
    basis = {"stamps": len(stamp_topics), "reflections": len(reflections), "persona": persona, "trials": len(trials)}
    has_history = bool(stamp_topics or reflections or trials)
    focus = focus_topic(stamp_topics, reflections, trials, interests) if has_history else None
    if focus is None:
        return {"basis": basis, "source": "fallback", "focus": None, "stages": start_here(interests, sessions)}

    stamps_here = stamp_topics.count(focus)
    reason = [f"{stamps_here} sesi {focus} di Passport"] if stamps_here else [f"Kamu menunjukkan minat pada {focus}"]
    ladder = {s["stage"]: s for s in next(p for p in pathways()["topics"] if p["topic"] == focus)["stages"]}
    orgs = {e["id"]: e for e in catalog["organizations"]}
    committees = {e["id"]: e for e in catalog["committees"]}

    now = [step(f"s-{s['id']}", "activity", str(s["activity_id"]), s["title"], reason, iso(s["starts"]), "terverifikasi")
           for s in sessions if s["topic"] == focus][:2]
    now = now or [step(f"t-{focus}", "trial", focus, f"Coba kelas singkat {focus}", [ladder["coba"]["note"]],
                       reliability="terverifikasi")]

    semester = [step(f"u-org-{o['id']}", "unit", f"org-{o['id']}", o["name"], ["Pendaftaran terbuka di UniTRY"],
                     f"{o['oprec_until']}T16:59:59Z", "terverifikasi") for o in oprec if o["topic"] == focus]
    gabung = ladder.get("gabung", {})
    for oid in gabung.get("orgs", []):
        e = orgs.get(oid)
        if not e:
            continue
        why = [f"Peran yang bisa dicoba: {gabung['role_hint']}", *([gabung["note"]] if gabung.get("note") else [])]
        semester.append(step(f"u-{oid}", "unit", oid, e["name"], why, guide_id=e.get("guide_id"),
                             sources=https_links(e.get("sources", []))))

    kontribusi = ladder.get("kontribusi", {})
    year = []
    for cid in kontribusi.get("committees", []):
        e = committees.get(cid)
        if not e or e.get("recruitment_status") == "ditutup":
            continue
        why = [f"Peran yang bisa dicoba: {kontribusi['role_hint']}"]
        if e.get("typical_window"):
            why.append(f"Biasanya buka {e['typical_window']} (perlu konfirmasi)")
        year.append(step(f"c-{cid}", "committee", cid, e["name"], why, guide_id=e.get("guide_id"),
                         sources=https_links(e.get("sources", []))))

    stages = [{"stage": k, "title": STAGE_TITLES[k], "steps": v} for k, v in
              (("now", now), ("semester", semester), ("year", year)) if v]
    return {"basis": basis, "source": "fallback", "focus": focus, "stages": stages}


def apply_ai(plan, ai_steps):
    """AI hanya boleh mengurutkan dan menambah satu alasan; alasan dari data tetap ada."""
    order = {s["key"]: i for i, s in enumerate(ai_steps)}
    why = {s["key"]: s["why"] for s in ai_steps}
    for stage in plan["stages"]:
        stage["steps"].sort(key=lambda s: order.get(s["key"], len(order)))
        for s in stage["steps"]:
            if s["key"] in why:
                s["why"] = [*s["why"], why[s["key"]]]
    return {**plan, "source": "ai"}
