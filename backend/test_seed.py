import tempfile
import time
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

from app import app, db, digest
from demo_seed import MIN_UPCOMING, SEED_OWNER, SEEDS, WIB, next_slot
from itb_catalog import load_catalog


class SeedCatalog(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "seed.sqlite"))
        self.patcher.start()
        self.runner = app.test_cli_runner()
        assert self.runner.invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def seed(self):
        result = self.runner.invoke(args=["seed-itb-demo"])
        self.assertEqual(result.exit_code, 0, result.output)
        return result.output

    def count(self, sql, *args):
        with app.app_context():
            return db().execute(sql, args).fetchone()[0]

    def test_every_seed_points_at_a_real_catalog_entry(self):
        ids = {o["id"] for o in load_catalog()["organizations"]}
        self.assertTrue({seed["catalog"] for seed in SEEDS} <= ids)

    def test_creates_organizers_activities_and_future_sessions(self):
        self.seed()
        self.assertEqual(self.count("select count(*) from orgs"), len(SEEDS))
        self.assertEqual(self.count("select count(*) from sprints"), len(SEEDS))
        self.assertGreaterEqual(self.count("select count(*) from sessions where published=1 and starts>strftime('%s','now')"), len(SEEDS) * MIN_UPCOMING)
        # Every organizer is clearly marked as sample data.
        self.assertEqual(self.count("select count(*) from orgs where name not like '%(contoh)'"), 0)
        self.assertEqual(self.count("select count(*) from provider_profile where description not like '%bukan jadwal resmi%'"), 0)

    def test_is_idempotent(self):
        self.seed()
        before = [self.count(f"select count(*) from {t}") for t in ("orgs", "sprints", "sessions", "activity_details")]
        self.seed()
        self.assertEqual(before, [self.count(f"select count(*) from {t}") for t in ("orgs", "sprints", "sessions", "activity_details")])

    def test_refreshes_sessions_that_have_passed(self):
        self.seed()
        with app.app_context(), db() as conn:
            conn.execute("update sessions set starts=starts-8640000, ends=ends-8640000")
        self.assertEqual(self.count("select count(*) from sessions where starts>strftime('%s','now')"), 0)
        self.seed()
        self.assertGreater(self.count("select count(*) from sessions where starts>strftime('%s','now')"), len(SEEDS))

    def test_catalog_api_serves_it_and_hides_the_owner_account(self):
        self.seed()
        sessions = self.client.get("/api/sessions").json
        self.assertGreater(len(sessions), len(SEEDS))
        with app.app_context(), db() as conn:
            conn.execute("insert into users(email,password) values ('murid@mahasiswa.itb.ac.id','x')")
            uid = conn.execute("select id from users where email='murid@mahasiswa.itb.ac.id'").fetchone()["id"]
            conn.execute("insert into tokens values (?,?,?)", (digest("murid"), uid, int(time.time()) + 3600))
        activities = self.client.get("/api/activities", headers={"Authorization": "Bearer murid"}).json
        titles = {a["title"] for a in activities}
        self.assertIn("Terbangkan Drone Pertamamu", titles)
        aksantara = next(a for a in activities if a["title"] == "Terbangkan Drone Pertamamu")
        self.assertEqual(aksantara["provider"]["name"], "Aksantara (contoh)")
        self.assertTrue(any(s["campus"] == "jatinangor" for a in activities for s in a["sessions"]))
        # The placeholder owner cannot sign in: not a student address, and no password matches.
        login = self.client.post("/api/auth/login", json={"email": SEED_OWNER, "password": "anything-at-all"})
        self.assertEqual(login.status_code, 400)

    def test_works_together_with_the_original_seed_demo_command(self):
        self.seed()
        result = self.runner.invoke(args=["seed-demo", SEED_OWNER])
        self.assertEqual(result.exit_code, 0, result.output)
        self.assertEqual(self.count("select count(*) from orgs where name='UKM Desain (contoh)'"), 1)

    def test_next_slot_is_always_in_the_future_on_the_right_weekday(self):
        base = datetime(2026, 11, 30, 3, tzinfo=timezone.utc)  # Senin 10.00 WIB
        for weekday in range(7):
            for hour in (8, 15, 19):
                slot = datetime.fromtimestamp(next_slot(base, weekday, hour, 30), WIB)
                self.assertEqual((slot.weekday(), slot.hour, slot.minute), (weekday, hour, 30))
                self.assertGreater(slot, base + timedelta(hours=6))
                self.assertLessEqual(slot, base + timedelta(days=8))
        self.assertEqual(next_slot(base, 0, 15, 0, skip=1) - next_slot(base, 0, 15, 0), 7 * 86400)


if __name__ == "__main__":
    unittest.main()
