import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from werkzeug.security import generate_password_hash

from app import app, db


class DeleteActivity(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "delete.sqlite"))
        self.patcher.start()
        assert app.test_cli_runner().invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def test_activity_with_views_reports_and_preferences_can_be_deleted(self):
        with app.app_context():
            conn = db()
            owner = conn.execute("insert into users(email,password) values ('o@mahasiswa.itb.ac.id',?) returning id", (generate_password_hash("password1"),)).fetchone()["id"]
            student = conn.execute("insert into users(email,password) values ('s@mahasiswa.itb.ac.id','x') returning id").fetchone()["id"]
            conn.execute("insert into consent values (?,?,?,1)", (owner, "v1", int(time.time())))
            org = conn.execute("insert into orgs(name,owner) values ('O',?) returning id", (owner,)).fetchone()["id"]
            conn.commit()
        token = self.client.post("/api/auth/login", json={"email": "o@mahasiswa.itb.ac.id", "password": "password1"}).json["token"]
        headers = {"Authorization": "Bearer " + token}
        made = self.client.post(f"/api/orgs/{org}/sprints", headers=headers, json={
            "title": "t", "activity": "a", "topic": "desain", "level": "all", "goals": ["coba-skill"], "formats": ["online"]})
        aid = made.json["id"]
        with app.app_context():
            db().execute("insert into activity_events values (?,?,?,?)", (student, aid, "view_activity", 1))
            db().execute("insert into reports values (?,?,?)", (student, aid, "spam"))
            db().commit()
        self.assertEqual(self.client.delete(f"/api/sprints/{aid}", headers=headers).status_code, 204)
        with app.app_context():
            for table in ("sprints", "activity_events", "reports"):
                column = "id" if table == "sprints" else "activity_id"
                self.assertEqual(db().execute(f"select count(*) from {table} where {column}=?", (aid,)).fetchone()[0], 0)


if __name__ == "__main__":
    unittest.main()
