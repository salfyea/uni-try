import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from app import DEMO_ORGANIZER, app, db
from demo_seed import SEEDS

PASSWORD = "organizer-demo-pass"


class DemoOrganizer(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "organizer.sqlite"))
        self.patcher.start()
        self.runner = app.test_cli_runner()
        assert self.runner.invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def invoke(self, *args):
        return self.runner.invoke(args=list(args))

    def count(self, sql, *args):
        with app.app_context():
            return db().execute(sql, args).fetchone()[0]

    def login(self, password=PASSWORD):
        response = self.client.post("/api/auth/login", json={"email": DEMO_ORGANIZER, "password": password})
        return response, {"Authorization": "Bearer " + response.json["token"]} if response.status_code == 200 else None

    def test_needs_sample_data_first(self):
        result = self.invoke("ensure-demo-organizer", "--password", PASSWORD)
        self.assertNotEqual(result.exit_code, 0)
        self.assertIn("seed-itb-demo", result.output)
        self.assertEqual(self.count("select count(*) from users where email=?", DEMO_ORGANIZER), 0)

    def test_organizer_owns_every_sample_provider_and_can_open_the_dashboard_api(self):
        self.assertEqual(self.invoke("seed-itb-demo").exit_code, 0)
        result = self.invoke("ensure-demo-organizer", "--password", PASSWORD)
        self.assertEqual(result.exit_code, 0, result.output)
        response, headers = self.login()
        self.assertEqual(response.status_code, 200)
        orgs = self.client.get("/api/me/orgs", headers=headers).json
        self.assertEqual(len(orgs), len(SEEDS))
        self.assertTrue(all(o["role"] == "owner" for o in orgs))
        first = orgs[0]["id"]
        self.assertEqual(self.client.get(f"/api/orgs/{first}/overview", headers=headers).status_code, 200)
        self.assertEqual(self.client.get(f"/api/orgs/{first}/team", headers=headers).status_code, 200)
        self.assertEqual(self.client.get(f"/api/orgs/{first}/sprints", headers=headers).status_code, 200)

    def test_is_idempotent_and_resets_the_password(self):
        self.invoke("seed-itb-demo")
        self.assertEqual(self.invoke("ensure-demo-organizer", "--password", PASSWORD).exit_code, 0)
        self.assertEqual(self.invoke("ensure-demo-organizer", "--password", "another-password").exit_code, 0)
        self.assertEqual(self.login()[0].status_code, 400)
        self.assertEqual(self.login("another-password")[0].status_code, 200)
        self.assertEqual(self.count("select count(*) from users where email=?", DEMO_ORGANIZER), 1)
        self.assertNotEqual(self.invoke("ensure-demo-organizer", "--password", "short").exit_code, 0)

    def test_reseeding_after_the_transfer_does_not_duplicate_providers(self):
        self.invoke("seed-itb-demo")
        self.invoke("ensure-demo-organizer", "--password", PASSWORD)
        before = [self.count(f"select count(*) from {t}") for t in ("orgs", "sprints", "sessions")]
        self.assertEqual(self.invoke("seed-itb-demo").exit_code, 0)
        self.assertEqual(before, [self.count(f"select count(*) from {t}") for t in ("orgs", "sprints", "sessions")])

    def test_organizer_account_is_protected_from_deletion_and_withdrawal(self):
        self.invoke("seed-itb-demo")
        self.invoke("ensure-demo-organizer", "--password", PASSWORD)
        _, headers = self.login()
        self.assertEqual(self.client.delete("/api/me/account", headers=headers, json={"password": PASSWORD}).status_code, 403)
        self.assertEqual(self.client.delete("/api/me/consent", headers=headers).status_code, 403)
        self.assertEqual(self.count("select count(*) from users where email=?", DEMO_ORGANIZER), 1)


class RefreshEndpoint(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "refresh.sqlite"))
        self.patcher.start()
        self.runner = app.test_cli_runner()
        assert self.runner.invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()
        self.env = patch.dict("os.environ", CRON_SECRET="scheduler-secret")
        self.env.start()
        self.headers = {"Authorization": "Bearer scheduler-secret"}
        self.url = "/api/internal/refresh-demo-data"

    def tearDown(self):
        self.env.stop()
        self.patcher.stop()
        self.directory.cleanup()

    def count(self, sql):
        with app.app_context():
            return db().execute(sql).fetchone()[0]

    def test_requires_the_scheduler_secret(self):
        self.assertEqual(self.client.get(self.url).status_code, 401)
        self.assertEqual(self.client.get(self.url, headers={"Authorization": "Bearer wrong"}).status_code, 401)
        with patch.dict("os.environ", CRON_SECRET=""):
            self.assertEqual(self.client.get(self.url, headers=self.headers).status_code, 401)

    def test_never_creates_sample_data_from_nothing(self):
        response = self.client.get(self.url, headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json, {"refreshed": False})
        self.assertEqual(self.count("select count(*) from orgs"), 0)
        self.assertEqual(self.count("select count(*) from users"), 0)

    def test_replaces_sessions_that_have_passed(self):
        self.assertEqual(self.runner.invoke(args=["seed-itb-demo"]).exit_code, 0)
        with app.app_context(), db() as conn:
            conn.execute("update sessions set starts=starts-8640000, ends=ends-8640000")
        self.assertEqual(self.count(f"select count(*) from sessions where starts>{int(time.time())}"), 0)
        response = self.client.get(self.url, headers=self.headers)
        self.assertTrue(response.json["refreshed"])
        self.assertGreater(response.json["sessions"], 0)
        self.assertGreater(self.count(f"select count(*) from sessions where starts>{int(time.time())}"), 0)
        self.assertEqual(response.headers["Cache-Control"], "no-store")

    def test_is_scheduled_daily_in_vercel_json(self):
        import json
        crons = json.loads((Path(__file__).with_name("vercel.json")).read_text(encoding="utf-8"))["crons"]
        self.assertIn({"path": self.url, "schedule": "0 1 * * *"}, crons)


if __name__ == "__main__":
    unittest.main()
