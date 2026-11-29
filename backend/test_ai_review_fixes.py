"""Tes temuan review Gelombang 1 (C1, I1 sampai I5, I7)."""
import json
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

import llm
from app import app, db

BACKEND = Path(__file__).parent


class EntryModule(unittest.TestCase):
    def test_app_loads_under_any_module_name(self):
        # Vercel bisa memuat app.py dengan nama modul lain; impor melingkar tidak boleh mematikan API.
        code = ("import importlib.util as u; s=u.spec_from_file_location('vc__handler__python','app.py');"
                "m=u.module_from_spec(s); s.loader.exec_module(m); assert 'ai' in m.app.blueprints")
        result = subprocess.run([sys.executable, "-c", code], cwd=BACKEND, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr[-500:])


class LlmDeadline(unittest.TestCase):
    def test_timeout_is_not_retried(self):
        calls = []

        def slow(*args, **kwargs):
            calls.append(1)
            raise TimeoutError()

        with patch.dict("os.environ", {"LLM_API_KEY": "k", "LLM_MODEL": "m"}), patch("llm._post", slow):
            with self.assertRaises(llm.LLMUnavailable):
                llm.complete_json("s", "u", validate=lambda d: d)
        self.assertEqual(len(calls), 1)

    def test_bad_timeout_setting_falls_back_to_default(self):
        with patch.dict("os.environ", {"LLM_API_KEY": "k", "LLM_MODEL": "m", "LLM_TIMEOUT_SECONDS": "abc"}), \
                patch("llm._post", lambda *a, **k: '{"ok": 1}'):
            self.assertEqual(llm.complete_json("s", "u", validate=lambda d: d), {"ok": 1})


class Api(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.config = patch.dict(app.config, DATABASE=str(Path(self.dir.name) / "t.db"))
        self.config.start()
        self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
        self.digest = patch("app.digest", lambda token: "h")
        self.digest.start()
        self.client = app.test_client()
        self.h = {"Authorization": "Bearer t"}
        now = int(time.time())
        with app.app_context(), db() as conn:
            conn.execute("insert into users(id,email,password) values (1,'a@mahasiswa.itb.ac.id','x'),(2,'o@mahasiswa.itb.ac.id','x')")
            conn.execute("insert into tokens values ('h',1,9999999999)")
            conn.execute("insert into profiles values (1, ?)", (json.dumps({"interests": ["robotika"]}),))
            conn.execute("insert into orgs values (1,'Klub Robot',2)")
            conn.execute("insert into sprints values (1,1,'Robot dasar','rakit','robotika','beginner')")
            conn.execute("insert into sessions(id,sprint_id,starts,ends,location,facilitator,capacity,published) values (1,1,?,?,'lab','kai',5,1)", (now - 90000, now - 86400))
            conn.execute("insert into bookings values (1,1,1)")
            conn.execute("insert into provider_profile values (1,'klub','Robotika',null,?)", ("2099-12-31",))

    def tearDown(self):
        self.digest.stop()
        self.config.stop()
        self.dir.cleanup()

    def persona(self, **extra):
        return self.client.post("/api/me/persona", headers=self.h,
                                json={"version": "v1", "depth": "quick", "signals": {"analitis": 2}, **extra})

    def valid(self, system, user, validate):
        ref = json.loads(user)["kandidat"][0]
        self.first_candidate = ref["nama"]
        return validate({"name": "Pengurai", "summary": "s", "strengths": ["a"], "watch_outs": ["b"],
                         "environments": ["c"], "roles": [{"label": "x", "why": "y"}],
                         "matches": [{"kind": ref["kind"], "ref": ref["ref"], "reason": "cocok"}]})

    def test_ai_needs_both_consent_and_the_request_flag(self):
        self.client.put("/api/me/ai-consent", headers=self.h)
        with patch("ai_routes.complete") as complete:
            self.assertEqual(self.persona(use_ai=False).json["source"], "fallback")
        complete.assert_not_called()
        with patch("ai_routes.complete", self.valid):
            self.assertEqual(self.persona(use_ai=True).json["source"], "ai")

    def test_matches_carry_the_candidate_name_not_ai_text(self):
        with patch("ai_routes.complete", self.valid):
            self.client.put("/api/me/ai-consent", headers=self.h)
            match = self.persona(use_ai=True).json["matches"][0]
        self.assertEqual(match["name"], self.first_candidate)
        fallback = self.persona().json["matches"]
        self.assertTrue(all(m["name"] for m in fallback))

    def test_withdrawing_consent_keeps_rule_based_results(self):
        self.persona()
        self.client.post("/api/me/path/refresh", headers=self.h)
        self.assertEqual(self.client.delete("/api/me/ai-consent", headers=self.h).status_code, 204)
        self.assertIsNotNone(self.client.get("/api/me/persona", headers=self.h).json)
        self.assertIsNotNone(self.client.get("/api/me/path", headers=self.h).json)

    def test_withdrawing_consent_removes_ai_results(self):
        self.client.put("/api/me/ai-consent", headers=self.h)
        with patch("ai_routes.complete", self.valid):
            self.persona(use_ai=True)
        self.client.delete("/api/me/ai-consent", headers=self.h)
        self.assertIsNone(self.client.get("/api/me/persona", headers=self.h).json)

    def test_free_text_answers_are_never_cached(self):
        self.client.put("/api/me/ai-consent", headers=self.h)
        with patch("ai_routes.complete", self.valid):
            self.persona(use_ai=True, depth="deep", open={"q1": "rahasia pribadi"})
        with app.app_context():
            self.assertIsNone(db().execute("select 1 from ai_cache").fetchone())

    def test_ai_path_reason_is_added_to_the_data_reasons(self):
        self.client.put("/api/me/ai-consent", headers=self.h)

        def fake(system, user, validate):
            keys = [c["key"] for c in json.loads(user)["kandidat"]]
            return validate({"steps": [{"key": "u-org-1", "why": "Cocok dengan latihanmu"},
                                       {"key": keys[0], "why": "Buka 12 Januari"}]})

        with patch("ai_routes.complete", fake):
            plan = self.client.post("/api/me/path/refresh", headers=self.h).json
        step = next(s for st in plan["stages"] for s in st["steps"] if s["key"] == "u-org-1")
        self.assertEqual(step["why"], ["Pendaftaran terbuka di UniTRY", "Cocok dengan latihanmu"])
        texts = [w for st in plan["stages"] for s in st["steps"] for w in s["why"]]
        self.assertNotIn("Buka 12 Januari", texts)


if __name__ == "__main__":
    unittest.main()
