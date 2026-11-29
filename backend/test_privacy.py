import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, db


class AccountPrivacy(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "test.db"))
        patcher.start()
        self.addCleanup(patcher.stop)
        mailer = patch("app.send_otp")
        self.mail = mailer.start()
        self.addCleanup(mailer.stop)
        self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
        self.client = app.test_client()

    def sign_up(self, email):
        credentials = {"email": email, "password": "privacy-example"}
        self.client.post("/api/auth/register", json={**credentials, "consent_version": "v1"})
        verified = self.client.post("/api/auth/verify", json={**credentials, "code": self.mail.call_args.args[1]})
        return credentials, {"Authorization": "Bearer " + verified.json["token"]}

    def test_erase_while_signed_in(self):
        client = self.client
        credentials, headers = self.sign_up("owner@mahasiswa.itb.ac.id")
        other = {"Authorization": "Bearer " + client.post("/api/login", json=credentials).json["token"]}
        with app.app_context(), db() as conn:
            conn.executescript("""insert into orgs values(1,'club',1);
                insert into sprints values(1,1,'a','b','c','all');
                insert into sessions values(1,1,10000,11000,'lab','kai',3,1);
                insert into bookings values(1,1,1);""")
        self.assertEqual(client.delete("/api/me/account", headers=headers, json={"password": "wrong"}).status_code, 401)
        self.assertEqual(client.delete("/api/me/account", headers=headers, json={"password": credentials["password"]}).status_code, 204)
        self.assertEqual(client.get("/api/me/orgs", headers=other).status_code, 401)
        with app.app_context():
            self.assertIsNone(db().execute("select 1 from users where email=?", (credentials["email"],)).fetchone())
            self.assertEqual(db().execute("select total from anonymous_attendance").fetchone()[0], 1)
            self.assertIsNone(db().execute("pragma foreign_key_check").fetchone())

    def test_withdrawn_account_is_locked_out_and_has_no_signed_out_deletion(self):
        client = self.client
        credentials, headers = self.sign_up("leaver@mahasiswa.itb.ac.id")
        self.assertEqual(client.delete("/api/me/consent", headers=headers).status_code, 204)
        self.assertEqual(client.get("/api/me/orgs", headers=headers).status_code, 401)
        self.assertEqual(client.post("/api/login", json=credentials).status_code, 403)
        # Jalur hapus akun tanpa masuk sudah dihapus.
        for path in ("/api/auth/deletion-otp", "/api/auth/delete-account"):
            self.assertIn(client.post(path, json={**credentials, "code": "000000"}).status_code, (404, 405), path)
        with app.app_context():
            self.assertIsNotNone(db().execute("select 1 from users where email=?", (credentials["email"],)).fetchone())

    def test_init_db_drops_the_old_deletion_codes_table(self):
        with app.app_context():
            self.assertIsNone(db().execute("select name from sqlite_master where name='deletion_codes'").fetchone())


if __name__ == "__main__":
    unittest.main()
