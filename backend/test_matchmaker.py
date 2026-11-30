import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

from app import WIB, app, db, digest, matching_slot


class Matchmaker(unittest.TestCase):
    def test_quiz_changes_order_and_scores_each_session(self):
        start = int(datetime(2030, 1, 7, 14, 50, tzinfo=WIB).timestamp())  # Monday
        with tempfile.TemporaryDirectory() as tmp, patch.dict(app.config,DATABASE=str(Path(tmp)/"test.db")), patch("app.time.time",return_value=start-86400):
            cli = app.test_cli_runner()
            self.assertEqual(cli.invoke(args=["init-db"]).exit_code,0)
            with app.app_context(), db() as conn:
                conn.executescript("insert into users values(1,'owner',''),(2,'student',''); insert into orgs values(1,'Design',1);")
                conn.executemany("insert into tokens values(?,?,?)", [(digest(str(i)),i,start+86400) for i in (1,2)])
            client = app.test_client()
            owner, student = ({"Authorization":"Bearer "+str(i)} for i in (1,2))
            base = dict(title="Studio",activity="Latihan",topic="desain",level="all")
            session = dict(starts=start,ends=start+1800,location="Lab",capacity=5,facilitator="Kai")
            for goal, style in [("coba-skill","offline"),("teman-proyek","online")]:
                saved = client.post("/api/orgs/1/sprints",headers=owner,json={**base,"goals":[goal],"formats":[style]})
                aid = saved.json["id"]
                durations = (30,90) if aid==1 else (30,)
                for minutes in durations:
                    sid = client.post(f"/api/sprints/{aid}/sessions",headers=owner,json={**session,"ends":start+60*minutes}).json["id"]
                    self.assertEqual(client.post(f"/api/sessions/{sid}/publish",headers=owner).status_code,204)
            tags = client.get("/api/tags",headers=student).json
            self.assertIn(("goal","teman-proyek"),[(tag["kind"],tag["slug"]) for tag in tags])
            self.assertEqual(client.put("/api/sprints/1",headers=owner,json=base).status_code,204)
            self.assertEqual(client.put("/api/sprints/1",headers=owner,json={**base,"goals":["unknown"]}).status_code,400)
            profile = dict(interests=["desain"],goals=["coba-skill"],format_prefs=["offline"],campus="ganesha",
                           max_duration_min=30,experience_level="beginner",slots=[{"weekday":0,"part":"sore"}])
            def recommendations(**changes):
                saved = client.put("/api/me/profile",headers=student,json={**profile,**changes})
                self.assertEqual(saved.status_code,204)
                return client.get("/api/me/recommendations",headers=student).json
            results = recommendations()
            self.assertEqual([r["session"]["id"] for r in results],[1,2,3])
            self.assertEqual([r["score"] for r in results],[1,.8,.65])
            self.assertEqual(results[1]["activity"]["duration_min"],90)
            self.assertIn("Pas untuk tujuanmu (Coba skill baru)",results[0]["reasons"])
            self.assertEqual(recommendations(goals=["teman-proyek"])[0]["session"]["id"],3)
            self.assertEqual(recommendations(goals=[],format_prefs=["online"])[0]["session"]["id"],3)
            tied = recommendations(goals=[],format_prefs=[])
            self.assertEqual([r["session"]["id"] for r in tied],[1,3,2])
            self.assertEqual(client.put("/api/sessions/3/booking",headers=student).status_code,204)
            self.assertNotIn(3,[r["session"]["id"] for r in recommendations()])

    def test_slot_boundaries_in_wib(self):
        boundary = int(datetime(2030,1,7,15,tzinfo=WIB).timestamp())
        slots = [{"weekday":0,"part":"sore"}]
        self.assertIsNone(matching_slot(boundary-600,boundary,slots))
        self.assertIsNotNone(matching_slot(boundary-600,boundary+1,slots))
