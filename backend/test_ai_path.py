import json
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

import llm
from app import app, db
from itb_catalog import load_catalog
from path_rules import pathways


class Pathways(unittest.TestCase):
    def test_every_id_exists_in_the_catalog(self):
        catalog = load_catalog()
        orgs = {e["id"] for e in catalog["organizations"]}
        committees = {e["id"] for e in catalog["committees"]}
        topics = pathways()["topics"]
        self.assertEqual([t["topic"] for t in topics], ["desain", "robotika", "ai", "film", "olahraga", "seni"])
        for t in topics:
            for s in t["stages"]:
                self.assertTrue(set(s.get("orgs", [])) <= orgs, t["topic"])
                self.assertTrue(set(s.get("committees", [])) <= committees, t["topic"])


class PathApi(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.config = patch.dict(app.config, DATABASE=str(Path(self.dir.name) / "t.db"))
        self.config.start()
        self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
        self.digest = patch("app.digest", lambda token: "h")
        self.digest.start()
        self.client = app.test_client()
        self.headers = {"Authorization": "Bearer t"}
        self.now = int(time.time())
        with app.app_context(), db() as conn:
            conn.execute("insert into users(id,email,password) values (1,'a@mahasiswa.itb.ac.id','x'),(2,'o@mahasiswa.itb.ac.id','x')")
            conn.execute("insert into tokens values ('h',1,9999999999)")

    def tearDown(self):
        self.digest.stop()
        self.config.stop()
        self.dir.cleanup()

    def seed_robotics(self, interests=("robotika",)):
        with app.app_context(), db() as conn:
            conn.execute("insert into profiles values (1, ?)", (json.dumps({"interests": list(interests)}),))
            conn.execute("insert into orgs values (1,'Klub Robot',2)")
            conn.execute("insert into sprints values (1,1,'Robot dasar','rakit','robotika','beginner')")
            conn.execute("insert into sessions(id,sprint_id,starts,ends,location,facilitator,capacity,published) values (1,1,?,?,'lab','kai',5,1)",
                         (self.now - 90000, self.now - 86400))
            conn.execute("insert into sessions(id,sprint_id,starts,ends,location,facilitator,capacity,published) values (2,1,?,?,'lab','kai',5,1)",
                         (self.now + 86400, self.now + 90000))
            conn.execute("insert into bookings values (1,1,1)")
            conn.execute("insert into reflections values (1,1,'seru','join',5)")
            conn.execute("insert into provider_profile values (1,'klub','Robotika','https://example.com/daftar',?)", ("2099-12-31",))

    def refresh(self, **body):
        return self.client.post("/api/me/path/refresh", headers=self.headers, json=body)

    def steps(self, plan, stage):
        return next((s["steps"] for s in plan["stages"] if s["stage"] == stage), [])

    def test_new_user_gets_a_start_here_path(self):
        plan = self.refresh().json
        self.assertEqual(plan["source"], "fallback")
        self.assertEqual(plan["basis"], {"stamps": 0, "reflections": 0, "persona": False, "trials": 0})
        self.assertEqual([s["stage"] for s in plan["stages"]], ["now"])
        self.assertEqual(plan["stages"][0]["title"], "Mulai dari sini")

    def test_history_builds_three_stages_with_dates_from_data(self):
        self.seed_robotics()
        plan = self.refresh().json
        now = self.steps(plan, "now")
        self.assertEqual((now[0]["key"], now[0]["kind"], now[0]["ref"]), ("s-2", "activity", "1"))
        self.assertEqual(now[0]["reliability"], "terverifikasi")
        self.assertIn("1 sesi robotika di Passport", now[0]["why"])
        semester = {s["ref"]: s for s in self.steps(plan, "semester")}
        self.assertEqual(semester["org-1"]["when"], "2099-12-31T16:59:59Z")
        self.assertEqual(semester["org-1"]["reliability"], "terverifikasi")
        self.assertEqual(semester["ukm-unit-robotika-uro"]["reliability"], "perlu_konfirmasi")
        self.assertIn("panitia-mechanical-festival-2025", [s["ref"] for s in self.steps(plan, "year")])

    def test_trial_ratings_steer_the_topic(self):
        plan = self.refresh(trials=[{"lesson_id": 4, "tags": ["seni"], "rating": 5}]).json
        self.assertEqual(plan["basis"]["trials"], 1)
        self.assertIn("ukm-itb-student-orchestra-iso", [s["ref"] for s in self.steps(plan, "semester")])

    def test_ai_can_reorder_and_explain_but_not_invent(self):
        self.seed_robotics()
        self.client.put("/api/me/ai-consent", headers=self.headers)

        def fake(system, user, validate):
            keys = [c["key"] for c in json.loads(user)["kandidat"]]
            return validate({"steps": [{"key": "c-palsu", "why": "unit karangan"},
                                       {"key": keys[-1], "why": "Ini cocok untukmu", "when": "2030-01-01"}]})

        with patch("ai_routes.complete", fake):
            plan = self.refresh().json
        self.assertEqual(plan["source"], "ai")
        refs = [s["key"] for st in plan["stages"] for s in st["steps"]]
        self.assertNotIn("c-palsu", refs)
        ai_step = next(s for st in plan["stages"] for s in st["steps"] if "Ini cocok untukmu" in s["why"])
        self.assertNotEqual(ai_step["when"], "2030-01-01")

    def test_missing_catalog_entries_do_not_break_refresh(self):
        self.seed_robotics()
        with patch("ai_routes.load_catalog", return_value={"organizations": [], "committees": []}):
            plan = self.refresh().json
        steps = [step for stage in plan["stages"] for step in stage["steps"]]
        self.assertFalse(any(s["kind"] == "committee" for s in steps))
        self.assertTrue(any(s["kind"] == "activity" for s in steps))

    def test_ai_failure_falls_back(self):
        self.seed_robotics()
        self.client.put("/api/me/ai-consent", headers=self.headers)
        with patch("ai_routes.complete", side_effect=llm.LLMUnavailable("down")):
            self.assertEqual(self.refresh().json["source"], "fallback")

    def test_step_state_get_and_delete(self):
        self.seed_robotics()
        key = self.steps(self.refresh().json, "now")[0]["key"]
        self.assertEqual(self.client.put(f"/api/me/path/steps/{key}", headers=self.headers, json={"state": "saved"}).status_code, 204)
        self.assertEqual(self.client.put(f"/api/me/path/steps/{key}", headers=self.headers, json={"state": "x"}).status_code, 400)
        self.assertEqual(self.client.put("/api/me/path/steps/tidak-ada", headers=self.headers, json={"state": "done"}).status_code, 404)
        plan = self.client.get("/api/me/path", headers=self.headers).json
        self.assertIn("generated_at", plan)
        self.assertEqual(self.steps(plan, "now")[0]["state"], "saved")
        self.assertEqual(self.client.delete("/api/me/path", headers=self.headers).status_code, 204)
        self.assertIsNone(self.client.get("/api/me/path", headers=self.headers).json)

    def test_refresh_limit(self):
        for _ in range(5):
            self.assertEqual(self.refresh().status_code, 200)
        self.assertEqual(self.refresh().status_code, 429)


if __name__ == "__main__":
    unittest.main()
