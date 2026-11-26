import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, checkin_code, db, digest


class Checkin(unittest.TestCase):
    def test_owner_display_walkin_and_retry(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(app.config, DATABASE=str(Path(tmp)/"qr.db")), patch("app.time.time", return_value=10000):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
            with app.app_context(), db() as conn:
                conn.executescript("""insert into users values(1,'owner',''),(2,'visitor','');
                    insert into orgs values(1,'club',1);
                    insert into sprints values(1,1,'a','b','c','all');
                    insert into activity_details(activity_id,kind) values(1,'meetup');
                    insert into sessions values(1,1,10000,11000,'lab','kai',null,1);""")
                conn.executemany("insert into tokens values(?,?,12000)", [(digest("o"),1),(digest("s"),2)])
            client = app.test_client()
            owner, student = ({"Authorization":"Bearer "+key} for key in ("o","s"))
            route = "/api/sessions/1"
            self.assertEqual(client.get(route+"/qr",headers=student).status_code,403)
            self.assertTrue(client.get(route+"/qr",headers=owner).json["image"].startswith("data:image/png"))
            with app.app_context():
                secret = db().execute("select secret from qr_keys").fetchone()[0]
            def scan(tick):
                return client.post(route+"/checkin",headers=student,json={"code":checkin_code(secret,tick)})
            self.assertEqual(scan(498).status_code,400)
            first = scan(499)
            self.assertEqual(first.status_code,200)
            self.assertEqual(scan(500).json,first.json)
            self.assertEqual(len(client.get("/api/me/passport",headers=student).json),1)
