import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, db


class AccountPrivacy(unittest.TestCase):
    def test_withdraw_and_erase(self):
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config,DATABASE=str(Path(directory)/"test.db")), patch("app.send_otp") as mail:
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code,0)
            client = app.test_client()
            credentials = {"email":"owner@mahasiswa.itb.ac.id","password":"privacy-example"}
            client.post("/api/auth/register",json={**credentials,"consent_version":"v1"})
            signup = mail.call_args.args[1]
            verified = client.post("/api/auth/verify",json={**credentials,"code":signup})
            headers = {"Authorization":"Bearer "+verified.json["token"]}
            other = {"Authorization":"Bearer "+client.post("/api/login",json=credentials).json["token"]}
            with app.app_context(), db() as conn:
                conn.executescript("""insert into orgs values(1,'club',1);
                    insert into sprints values(1,1,'a','b','c','all');
                    insert into sessions values(1,1,10000,11000,'lab','kai',3,1);
                    insert into bookings values(1,1,1);""")
            self.assertEqual(client.delete("/api/me/account",headers=headers,json={"password":"wrong"}).status_code,401)
            self.assertEqual(client.delete("/api/me/consent",headers=headers).status_code,204)
            self.assertEqual(client.get("/api/me/orgs",headers=other).status_code,401)
            self.assertEqual(client.post("/api/login",json=credentials).status_code,403)
            self.assertEqual(client.post("/api/auth/delete-account",json={**credentials,"code":signup}).status_code,400)
            self.assertEqual(client.post("/api/auth/deletion-otp",json=credentials).status_code,202)
            self.assertEqual(client.post("/api/auth/deletion-otp",json=credentials).status_code,429)
            code = mail.call_args.args[1]
            self.assertEqual(client.post("/api/auth/delete-account",json={**credentials,"code":code}).status_code,204)
            with app.app_context():
                self.assertIsNone(db().execute("select 1 from users where email=?", (credentials["email"],)).fetchone())
                self.assertEqual(db().execute("select total from anonymous_attendance").fetchone()[0],1)
                self.assertIsNone(db().execute("pragma foreign_key_check").fetchone())
