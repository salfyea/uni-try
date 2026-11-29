import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from app import app, db, digest, erase_account
from trial import validate_lesson


class TrialProduction(unittest.TestCase):
    def setUp(self):
        directory = self.enterContext(TemporaryDirectory())
        self.enterContext(patch.dict(app.config, DATABASE=str(Path(directory) / "test.db")))
        cli = app.test_cli_runner()
        for command in ("init-db", "seed-trial-lessons") * 2:
            result = cli.invoke(args=[command])
            self.assertEqual(result.exit_code, 0, result.exception)
        with app.app_context(), db() as conn:
            conn.execute("insert into users(id,email,password) values (1,'student@example.org','x'),(2,'owner@example.org','x')")
            for uid, token in [(1, "student"), (2, "owner")]:
                conn.execute("insert into tokens values (?,?,?)", (digest(token), uid, 9999999999))
            conn.execute("insert into orgs(id,name,owner) values (1,'Test',2)")
            conn.execute("update trial_lessons set provider_id=1 where id=1")
        self.client = app.test_client()
        self.student = {"Authorization": "Bearer student"}
        self.owner = {"Authorization": "Bearer owner"}

    def test_trial_lifecycle(self):
        lesson = self.client.get("/api/trial-lessons?tag=desain&q=UI").json
        self.assertEqual(len(lesson), 1)
        self.assertNotIn("steps", lesson[0])
        route = "/api/trial-lessons/1"
        self.assertEqual(self.client.get(route).status_code, 401)
        detail = self.client.get(route, headers=self.student).json
        validate_lesson(detail)
        detail["steps"] = [{"type": "blocks", "grid": ["SF", "S"]}]
        with self.assertRaises(ValueError):
            validate_lesson(detail)
        for rating, status in [(True, 400), (6, 400), (3, 204), (5, 204)]:
            self.assertEqual(self.client.put(route + "/attempt", headers=self.student, json={
                "rating": rating, "signals": {}, "note": "private-note"}).status_code, status)
        self.assertEqual(len(self.client.get("/api/me/trial-attempts", headers=self.student).json), 1)
        self.assertEqual(self.client.get("/api/me/trial-attempts", headers=self.owner).json, [])
        self.assertEqual(self.client.get("/api/me/passport", headers=self.student).json, [])
        stamps = self.client.get("/api/me/passport?include=trial", headers=self.student).json
        self.assertEqual([s["kind"] for s in stamps], ["trial"])
        summary = self.client.get("/api/orgs/1/overview", headers=self.owner).json
        self.assertEqual(summary["trial_lessons"], [{"title": detail["title"], "completed": 1, "average_rating": 5}])
        self.assertNotIn("private-note", json.dumps(summary))
        with app.app_context(), db() as conn:
            erase_account(1)
            self.assertIsNone(conn.execute("select 1 from trial_attempts").fetchone())

    def test_concurrent_persona_quota(self):
        def post(_):
            result = app.test_client().post("/api/me/persona", headers=self.student,
                json={"version": "v1", "depth": "quick", "signals": {}})
            if result.status_code == 429:
                self.assertGreater(int(result.headers["Retry-After"]), 0)
            return result.status_code
        with ThreadPoolExecutor(max_workers=6) as pool:
            statuses = list(pool.map(post, range(8)))
        self.assertEqual(sorted(statuses), [201]*3 + [429]*5)

    def test_retry_respects_global_budget(self):
        self.client.put("/api/me/ai-consent", headers=self.student)
        with patch.dict("os.environ", {"LLM_API_KEY":"test", "LLM_MODEL":"test", "LLM_DAILY_BUDGET_CALLS":"1"}), \
                patch("llm._post", return_value=("{}", {"prompt_tokens": 8, "completion_tokens": 2})) as post:
            response = self.client.post("/api/me/persona", headers=self.student, json={
                "version":"v1","depth":"quick","signals":{},"use_ai":True})
        self.assertEqual(response.status_code, 429)
        self.assertIn("Retry-After", response.headers)
        self.assertEqual(post.call_count, 1)
        with app.app_context():
            meter = db().execute("select * from ai_meter where user_id=1").fetchone()
            self.assertEqual((meter["input_tokens"], meter["output_tokens"]), (8, 2))

    def test_old_question_version(self):
        self.assertEqual(self.client.post("/api/me/persona", headers=self.student,
            json={"version": "old", "depth": "quick", "signals": {}}).status_code, 400)
