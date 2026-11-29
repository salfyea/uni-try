import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from werkzeug.security import generate_password_hash

from app import DEMO_BOOKING_LIMIT, DEMO_EMAIL, app, db

PASSWORD = "demo-unitry-2026"
OTHER = "someone@mahasiswa.itb.ac.id"


class DemoAccount(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "test.sqlite"))
        self.patcher.start()
        self.runner = app.test_cli_runner()
        assert self.runner.invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def ensure(self, password=PASSWORD):
        return self.runner.invoke(args=["ensure-demo-user", "--password", password])

    def login(self, email=DEMO_EMAIL, password=PASSWORD):
        response = self.client.post("/api/auth/login", json={"email": email, "password": password})
        return response, {"Authorization": "Bearer " + response.json["token"]} if response.status_code == 200 else None

    def add_sessions(self, count):
        """A verified organiser with `count` upcoming published sessions of capacity 10."""
        with app.app_context(), db() as conn:
            conn.execute("insert into users(email,password) values (?,?)", ("owner@mahasiswa.itb.ac.id", "x"))
            owner = conn.execute("select id from users where email=?", ("owner@mahasiswa.itb.ac.id",)).fetchone()["id"]
            conn.execute("insert into orgs values(1,'club',?)", (owner,))
            conn.execute("insert into sprints values(1,1,'a','b','c','all')")
            for i in range(count):
                start = int(time.time()) + 86400 * (i + 1)
                conn.execute("insert into sessions values(?,?,?,?,?,?,?,?)", (i + 1, 1, start, start + 3600, "lab", "kai", 10, 1))

    def add_normal_user(self):
        with app.app_context(), db() as conn:
            conn.execute("insert into users(email,password) values (?,?)", (OTHER, generate_password_hash("normal-password")))
            uid = conn.execute("select id from users where email=?", (OTHER,)).fetchone()["id"]
            conn.execute("insert into consent values (?,?,?,1)", (uid, "v1", int(time.time())))

    def test_command_creates_a_verified_account_with_a_profile(self):
        result = self.ensure()
        self.assertEqual(result.exit_code, 0, result.output)
        response, headers = self.login()
        self.assertEqual(response.status_code, 200)
        profile = self.client.get("/api/me/profile", headers=headers)
        self.assertEqual(profile.status_code, 200)
        self.assertEqual(profile.json["campus"], "ganesha")

    def test_command_is_idempotent_and_resets_the_password(self):
        self.assertEqual(self.ensure().exit_code, 0)
        self.assertEqual(self.ensure("another-password").exit_code, 0)
        self.assertEqual(self.login()[0].status_code, 400)
        self.assertEqual(self.login(password="another-password")[0].status_code, 200)
        with app.app_context():
            self.assertEqual(db().execute("select count(*) from users where email=?", (DEMO_EMAIL,)).fetchone()[0], 1)

    def test_command_rejects_a_short_password_and_revives_a_locked_account(self):
        self.assertNotEqual(self.ensure("short").exit_code, 0)
        self.assertEqual(self.ensure().exit_code, 0)
        for _ in range(9):
            self.login(password="wrong-password")
        self.assertEqual(self.login()[0].status_code, 429)
        self.assertEqual(self.ensure().exit_code, 0)
        self.assertEqual(self.login()[0].status_code, 200)

    def test_demo_account_cannot_be_deleted_or_withdrawn(self):
        self.ensure()
        _, headers = self.login()
        for body in ({"password": PASSWORD}, {"password": "wrong-password"}, {}):
            self.assertEqual(self.client.delete("/api/me/account", headers=headers, json=body).status_code, 403)
        self.assertEqual(self.client.delete("/api/me/consent", headers=headers).status_code, 403)
        # Jalur hapus tanpa masuk sudah tidak ada, jadi akun demo juga tidak bisa dihapus lewat sana.
        self.assertIn(
            self.client.post("/api/auth/delete-account", json={"email": DEMO_EMAIL, "password": PASSWORD}).status_code, (404, 405)
        )
        with app.app_context():
            self.assertIsNotNone(db().execute("select 1 from users where email=?", (DEMO_EMAIL,)).fetchone())
            self.assertIsNone(db().execute("select 1 from withdrawals").fetchone())
        # Still signed in and usable afterwards.
        self.assertEqual(self.client.get("/api/me/profile", headers=headers).status_code, 200)

    def test_demo_account_is_limited_to_a_few_active_bookings(self):
        self.add_sessions(DEMO_BOOKING_LIMIT + 2)
        self.ensure()
        _, headers = self.login()
        for sid in range(1, DEMO_BOOKING_LIMIT + 1):
            self.assertEqual(self.client.put(f"/api/sessions/{sid}/booking", headers=headers).status_code, 204)
        # Booking the same session again is not a new booking.
        self.assertEqual(self.client.put("/api/sessions/1/booking", headers=headers).status_code, 204)
        over = self.client.put(f"/api/sessions/{DEMO_BOOKING_LIMIT + 1}/booking", headers=headers)
        self.assertEqual(over.status_code, 409)
        self.assertIn("dibatasi", over.json["error"])
        # Cancelling frees a place.
        self.assertEqual(self.client.delete("/api/sessions/1/booking", headers=headers).status_code, 204)
        self.assertEqual(self.client.put(f"/api/sessions/{DEMO_BOOKING_LIMIT + 1}/booking", headers=headers).status_code, 204)

    def test_other_accounts_keep_their_normal_rights(self):
        self.add_sessions(DEMO_BOOKING_LIMIT + 2)
        self.add_normal_user()
        _, headers = self.login(OTHER, "normal-password")
        for sid in range(1, DEMO_BOOKING_LIMIT + 3):
            self.assertEqual(self.client.put(f"/api/sessions/{sid}/booking", headers=headers).status_code, 204)
        self.assertEqual(
            self.client.delete("/api/me/account", headers=headers, json={"password": "normal-password"}).status_code, 204
        )


if __name__ == "__main__":
    unittest.main()
