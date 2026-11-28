import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, db
from sso_itb import is_itb_email

EMAIL = "victim@mahasiswa.itb.ac.id"


def fresh_client(directory):
    patcher = patch.dict(app.config, DATABASE=str(Path(directory) / "test.sqlite"))
    patcher.start()
    assert app.test_cli_runner().invoke(args=["init-db"]).exit_code == 0
    return app.test_client(), patcher


class Hardening(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.client, self.patcher = fresh_client(self.directory.name)

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def register(self, mail, password="attacker-password"):
        return self.client.post("/api/auth/register", json={"email": EMAIL, "password": password, "consent_version": "v1"})

    def test_login_locks_after_repeated_misses_and_clears_on_success(self):
        with patch("app.send_otp") as mail, patch("app.time.time", return_value=5000):
            self.register(mail, "right-password")
            self.client.post("/api/auth/verify", json={"email": EMAIL, "code": mail.call_args.args[1]})
            wrong = {"email": EMAIL, "password": "nope-nope-nope"}
            for _ in range(8):
                self.assertEqual(self.client.post("/api/auth/login", json=wrong).status_code, 400)
            blocked = self.client.post("/api/auth/login", json={"email": EMAIL, "password": "right-password"})
            self.assertEqual(blocked.status_code, 429)
            self.assertIn("Retry-After", blocked.headers)
        with patch("app.time.time", return_value=5000 + 901):
            self.assertEqual(self.client.post("/api/auth/login", json={"email": EMAIL, "password": "right-password"}).status_code, 200)
            # A good login resets the counter.
            for _ in range(5):
                self.client.post("/api/auth/login", json={"email": EMAIL, "password": "nope-nope-nope"})
            self.assertEqual(self.client.post("/api/auth/login", json={"email": EMAIL, "password": "right-password"}).status_code, 200)
            for _ in range(7):
                self.client.post("/api/auth/login", json={"email": EMAIL, "password": "nope-nope-nope"})
            self.assertEqual(self.client.post("/api/auth/login", json={"email": EMAIL, "password": "right-password"}).status_code, 200)

    def test_unknown_email_is_throttled_too(self):
        for _ in range(8):
            self.client.post("/api/auth/login", json={"email": "ghost@mahasiswa.itb.ac.id", "password": "whatever-pass"})
        self.assertEqual(self.client.post("/api/auth/login", json={"email": "ghost@mahasiswa.itb.ac.id", "password": "whatever-pass"}).status_code, 429)

    def test_unverified_signup_cannot_survive_sso_sign_in(self):
        from app import sso_sign_in
        with patch("app.send_otp") as mail:
            self.assertEqual(self.register(mail, "attacker-password").status_code, 201)
        with app.test_request_context():
            result = sso_sign_in(EMAIL)
        self.assertIn("token", result)
        # The stranger's password no longer opens the account that the real owner just verified.
        self.assertEqual(self.client.post("/api/auth/login", json={"email": EMAIL, "password": "attacker-password"}).status_code, 400)

    def test_second_signup_replaces_the_password_of_an_unverified_account(self):
        with patch("app.send_otp") as mail, patch("app.time.time", return_value=9000) as clock:
            self.assertEqual(self.register(mail, "attacker-password").status_code, 201)
            clock.return_value = 9100
            self.assertEqual(self.register(mail, "owner-password!").status_code, 201)
            self.client.post("/api/auth/verify", json={"email": EMAIL, "code": mail.call_args.args[1]})
            self.assertEqual(self.client.post("/api/auth/login", json={"email": EMAIL, "password": "attacker-password"}).status_code, 400)
            self.assertEqual(self.client.post("/api/auth/login", json={"email": EMAIL, "password": "owner-password!"}).status_code, 200)
            # Once verified, nobody can sign up over it.
            clock.return_value = 9300
            self.assertEqual(self.register(mail, "third-password").status_code, 409)

    def test_sso_account_deletes_with_email_confirmation(self):
        from app import sso_sign_in
        with app.test_request_context():
            token = sso_sign_in(EMAIL)["token"]
        headers = {"Authorization": "Bearer " + token}
        self.assertEqual(self.client.delete("/api/me/account", headers=headers, json={"password": "x"}).status_code, 401)
        self.assertEqual(self.client.delete("/api/me/account", headers=headers, json={"confirm_email": "other@mahasiswa.itb.ac.id"}).status_code, 401)
        self.assertEqual(self.client.delete("/api/me/account", headers=headers, json={"confirm_email": EMAIL.upper()}).status_code, 204)
        with app.app_context():
            self.assertIsNone(db().execute("select 1 from users where email=?", (EMAIL,)).fetchone())
            self.assertIsNone(db().execute("select 1 from auth_throttle").fetchone())

    def test_errors_are_json_and_pages_carry_security_headers(self):
        with patch("app.db", side_effect=RuntimeError("boom")):
            response = self.client.get("/api/sessions")
        self.assertEqual(response.status_code, 500)
        self.assertEqual(response.json, {"error": "Terjadi kesalahan di server. Coba lagi nanti."})
        self.assertNotIn("boom", response.get_data(as_text=True))
        page = self.client.get("/dashboard")
        self.assertEqual(page.headers["X-Content-Type-Options"], "nosniff")
        self.assertEqual(page.headers["X-Frame-Options"], "DENY")
        self.assertIn("frame-ancestors 'none'", page.headers["Content-Security-Policy"])
        self.assertIn("script-src 'self';", page.headers["Content-Security-Policy"])
        self.assertEqual(self.client.get("/api/sessions").headers["Cache-Control"], "no-store")
        self.assertNotIn(b"password123", page.data)

    def test_sign_in_still_works_before_init_db_creates_the_throttle_table(self):
        with patch("app.send_otp") as mail:
            self.register(mail, "early-deploy-pass")
            self.client.post("/api/auth/verify", json={"email": EMAIL, "code": mail.call_args.args[1]})
        with app.app_context(), db() as conn:
            conn.execute("drop table auth_throttle")
        good = {"email": EMAIL, "password": "early-deploy-pass"}
        self.assertEqual(self.client.post("/api/auth/login", json=good).status_code, 200)
        self.assertEqual(self.client.post("/api/auth/login", json={**good, "password": "wrong-password"}).status_code, 400)
        token = self.client.post("/api/auth/login", json=good).json["token"]
        headers = {"Authorization": "Bearer " + token}
        self.assertEqual(self.client.delete("/api/me/account", headers=headers, json={"password": "early-deploy-pass"}).status_code, 204)

    def test_itb_email_must_match_exactly(self):
        self.assertTrue(is_itb_email("13521099@mahasiswa.itb.ac.id"))
        self.assertTrue(is_itb_email("dosen@itb.ac.id"))
        for bad in ("evil@gmail.com@itb.ac.id", "x@itb.ac.id.evil.com", "@itb.ac.id", "a b@itb.ac.id", "x@evilitb.ac.id"):
            self.assertFalse(is_itb_email(bad), bad)

    def test_session_times_are_bounded(self):
        with patch("app.send_otp") as mail:
            self.register(mail, "organizer-password")
            token = self.client.post("/api/auth/verify", json={"email": EMAIL, "code": mail.call_args.args[1]}).json["token"]
        headers = {"Authorization": "Bearer " + token}
        with app.app_context(), db() as conn:
            conn.executescript("insert into orgs values(1,'club',1); insert into sprints values(1,1,'a','b','c','all');")
        base = {"location": "lab", "facilitator": "kai", "capacity": 5}
        def create(starts, ends, **extra):
            return self.client.post("/api/sprints/1/sessions", headers=headers, json={**base, "starts": starts, "ends": ends, **extra}).status_code
        self.assertEqual(create(2**52, 2**52 + 3600), 400)
        self.assertEqual(create(4000000000, 4000000000 + 4 * 86400), 400)
        self.assertEqual(create(4000000000, 4000003600, capacity=10**7), 400)
        self.assertEqual(create(4000000000, 4000003600), 201)

    def test_repeated_identical_report_is_ignored(self):
        with patch("app.send_otp") as mail:
            self.register(mail, "reporter-password")
            token = self.client.post("/api/auth/verify", json={"email": EMAIL, "code": mail.call_args.args[1]}).json["token"]
        headers = {"Authorization": "Bearer " + token}
        with app.app_context(), db() as conn:
            conn.executescript("insert into orgs values(1,'club',1); insert into sprints values(1,1,'a','b','c','all');"
                               "insert into sessions values(1,1,4000000000,4000003600,'lab','kai',3,1);")
        for _ in range(3):
            self.assertEqual(self.client.post("/api/reports", headers=headers, json={"activity_id": 1, "reason": "spam"}).status_code, 201)
        with app.app_context():
            self.assertEqual(db().execute("select count(*) from reports").fetchone()[0], 1)


if __name__ == "__main__":
    unittest.main()
