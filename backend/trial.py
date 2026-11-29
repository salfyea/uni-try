"""Server-owned trial curriculum and private, repeatable completion records."""
import json
import time
from pathlib import Path

import click
from flask import abort, g, jsonify, request

from persona_rules import SIGNALS


# Panggung interaktif yang dikenal aplikasi (mobile/lib/models/trial_lesson.dart).
STAGES = ("problem", "declutter", "focus", "contrast", "sun", "recap")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def short(value, limit=500):
    return isinstance(value, str) and 0 < len(value.strip()) <= limit


def reachable(grid):
    start = next((x, y) for y, row in enumerate(grid) for x, cell in enumerate(row) if cell == "S")
    pending, seen = [start], {start}
    while pending:
        x, y = pending.pop()
        if grid[y][x] == "F":
            return True
        for nx, ny in ((x+1, y), (x-1, y), (x, y+1), (x, y-1)):
            if (0 <= ny < len(grid) and 0 <= nx < len(grid[0]) and
                    grid[ny][nx] != "#" and (nx, ny) not in seen):
                pending.append((nx, ny))
                seen.add((nx, ny))
    return False


def validate_lesson(lesson):
    require(isinstance(lesson, dict), "Kelas harus berupa objek.")
    require(type(lesson.get("id")) is int and lesson["id"] > 0, "ID kelas tidak valid.")
    for field in ("slug", "title"):
        require(short(lesson.get(field), 160), f"{field} tidak valid.")
    require(lesson.get("level") in ("beginner", "intermediate", "advanced"), "Level tidak valid.")
    require(type(lesson.get("est_minutes")) is int and 1 <= lesson["est_minutes"] <= 120, "Durasi tidak valid.")
    tags = lesson.get("tags")
    require(isinstance(tags, list) and 1 <= len(tags) <= 8 and all(short(t, 60) for t in tags), "Tag tidak valid.")
    steps = lesson.get("steps")
    require(isinstance(steps, list) and 1 <= len(steps) <= 30, "Langkah tidak valid.")
    for step in steps:
        require(isinstance(step, dict), "Langkah harus berupa objek.")
        if "label" in step:
            require(short(step["label"], 24), "Nama langkah tidak valid.")
        if "stage" in step:
            stage = step["stage"]
            require(isinstance(stage, dict) and stage.get("kind") in STAGES
                    and all(short(stage.get(field)) for field in ("title", "task", "tip")), "Panggung tidak valid.")
        kind = step.get("type")
        require(kind in ("info", "choice", "scenario", "blocks", "fix_code", "predict", "reflect"), "Jenis langkah tidak dikenal.")
        if kind == "blocks":
            grid = step.get("grid")
            require(isinstance(grid, list) and 1 <= len(grid) <= 16 and
                    all(short(row, 16) and set(row) <= set("S.F#") for row in grid) and
                    len({len(row) for row in grid}) == 1 and
                    all("".join(grid).count(mark) == 1 for mark in "SF"), "Grid tidak valid.")
            require(reachable(grid), "Bendera tidak dapat dicapai.")
            allowed = step.get("allowed")
            require(isinstance(allowed, list) and allowed and all(block in ("maju", "kiri", "kanan", "ulangi3") for block in allowed)
                    and type(step.get("max_blocks")) is int and 1 <= step["max_blocks"] <= 64, "Blok tidak valid.")
            solution = step.get("solution", [])
            require(isinstance(solution, list) and len(solution) <= step["max_blocks"] and
                    all(block in allowed for block in solution), "Solusi tidak valid.")
            continue
        if "explain" in step:
            require(short(step["explain"]), "Penjelasan tidak valid.")
        require(short(step.get("text" if kind in ("info", "scenario") else "prompt")), "Teks langkah tidak valid.")
        if kind in ("choice", "scenario", "predict"):
            options = step.get("options")
            require(isinstance(options, list) and 2 <= len(options) <= 12, "Pilihan tidak valid.")
            if kind == "predict":
                require(all(short(option) for option in options) and type(step.get("answer")) is int
                        and 0 <= step["answer"] < len(options), "Jawaban tidak valid.")
            else:
                require(all(isinstance(o, dict) and short(o.get("id"), 32) and short(o.get("label")) for o in options),
                        "Label pilihan tidak valid.")
                ids = {o["id"] for o in options}
                require(len(ids) == len(options) and (kind != "choice" or step.get("answer") in ids), "ID pilihan tidak valid.")
        if kind in ("predict", "fix_code"):
            lines = step.get("lines" if kind == "fix_code" else "code")
            require(isinstance(lines, list) and 1 <= len(lines) <= 30 and all(short(line) for line in lines), "Kode tidak valid.")
            if kind == "fix_code":
                require(type(step.get("bug_line")) is int and 0 <= step["bug_line"] < len(lines), "Indeks baris tidak valid.")


def register(app, db, authenticated, iso):
    @app.cli.command("seed-trial-lessons")
    def seed():
        lessons = json.loads((Path(__file__).parent / "data/trial/lessons.json").read_text("utf-8"))
        with db() as conn:
            conn.execute("begin immediate")
            for lesson in lessons:
                validate_lesson(lesson)
                conn.execute("""insert into trial_lessons(id,slug,content) values (?,?,?)
                    on conflict(id) do update set slug=excluded.slug,content=excluded.content""",
                    (lesson["id"], lesson["slug"], json.dumps(lesson, ensure_ascii=False)))
        click.echo(f"{len(lessons)} kelas siap.")

    @app.get("/api/trial-lessons")
    def trial_lessons():
        query = request.args.get("q", "").strip().casefold()
        tag = request.args.get("tag")
        items = []
        for row in db().execute("select content from trial_lessons order by id"):
            lesson = json.loads(row["content"])
            if (not tag or tag in lesson["tags"]) and query in " ".join([lesson["title"], *lesson["tags"]]).casefold():
                items.append({k: v for k, v in lesson.items() if k != "steps"})
        return jsonify(items)

    @app.get("/api/trial-lessons/<int:lid>")
    @authenticated
    def trial_detail(lid):
        row = db().execute("select content from trial_lessons where id=?", (lid,)).fetchone()
        if not row:
            abort(404, "Kelas tidak ditemukan.")
        return jsonify(json.loads(row["content"]))

    @app.put("/api/trial-lessons/<int:lid>/attempt")
    @authenticated
    def trial_attempt(lid):
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            abort(400, "Data percobaan tidak valid.")
        rating, signals, note = data.get("rating"), data.get("signals"), data.get("note", "")
        if (type(rating) is not int or not 1 <= rating <= 5 or not isinstance(note, str) or len(note) > 280
                or not isinstance(signals, dict) or any(k not in SIGNALS or type(v) is not int or not 0 <= v <= 100
                                                       for k, v in signals.items())):
            abort(400, "Rating, sinyal, atau catatan tidak valid.")
        with db() as conn:
            if not conn.execute("select 1 from trial_lessons where id=?", (lid,)).fetchone():
                abort(404, "Kelas tidak ditemukan.")
            conn.execute("""insert into trial_attempts values (?,?,?,?,?,?) on conflict(user_id,lesson_id)
                do update set rating=excluded.rating,signals=excluded.signals,note=excluded.note""",
                (g.uid, lid, rating, json.dumps(signals), note, int(time.time())))
        return "", 204

    @app.get("/api/me/trial-attempts")
    @authenticated
    def trial_attempts():
        return jsonify([dict(lesson_id=r["lesson_id"], rating=r["rating"], finished_at=iso(r["finished_at"]))
                        for r in db().execute("""select lesson_id,rating,finished_at from trial_attempts
                            where user_id=? order by finished_at desc, lesson_id""", (g.uid,))])
