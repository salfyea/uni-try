import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from app import DEMO_EMAIL, DEMO_ORGANIZER, app, db, mask_email


class DemoLogin(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "demo-login.sqlite"))
        self.patcher.start()
        self.runner = app.test_cli_runner()
        assert self.runner.invoke(args=["init-db"]).exit_code == 0
        assert self.runner.invoke(args=["seed-itb-demo"]).exit_code == 0
        self.client = app.test_client()

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def provision(self):
        assert self.runner.invoke(args=["ensure-demo-organizer"]).exit_code == 0
        assert self.runner.invoke(args=["ensure-demo-user", "--password", "demo-pass-123"]).exit_code == 0

    def enter(self, role="organizer"):
        response = self.client.post("/api/auth/demo", json={"role": role})
        self.assertEqual(response.status_code, 200, response.json)
        return {"Authorization": "Bearer " + response.json["token"]}

    def sql(self, query, *args):
        with app.app_context():
            return db().execute(query, args).fetchall()

    def test_not_provisioned_is_a_clear_404(self):
        response = self.client.post("/api/auth/demo", json={"role": "organizer"})
        self.assertEqual(response.status_code, 404)
        self.assertIn("belum disiapkan", response.json["error"])

    def test_unknown_role_is_rejected(self):
        self.provision()
        self.assertEqual(self.client.post("/api/auth/demo", json={"role": "admin"}).status_code, 400)
        self.assertEqual(self.client.post("/api/auth/demo", json={}).status_code, 400)

    def test_organizer_gets_the_dashboard_without_any_password(self):
        self.provision()
        headers = self.enter()
        self.assertEqual(self.client.post("/api/auth/demo", json={"role": "organizer"}).json["user"]["email"], DEMO_ORGANIZER)
        orgs = self.client.get("/api/me/orgs", headers=headers).json
        self.assertTrue(orgs and all(o["role"] == "owner" for o in orgs))
        self.assertEqual(self.client.get(f"/api/orgs/{orgs[0]['id']}/overview", headers=headers).status_code, 200)

    def test_student_role_signs_in_as_the_student_demo(self):
        self.provision()
        headers = self.enter("student")
        self.assertEqual(self.client.get("/api/me/bookings", headers=headers).status_code, 200)
        self.assertEqual(self.client.post("/api/auth/demo", json={"role": "student"}).json["user"]["email"], DEMO_EMAIL)

    def test_the_random_password_cannot_be_guessed_into_a_normal_login(self):
        self.provision()
        response = self.client.post("/api/auth/login", json={"email": DEMO_ORGANIZER, "password": "pengurus-demo"})
        self.assertEqual(response.status_code, 400)

    def test_token_table_is_capped(self):
        self.provision()
        for _ in range(60):
            self.client.post("/api/auth/demo", json={"role": "organizer"})
        count = self.sql("select count(*) from tokens t join users u on u.id=t.user_id where u.email=?", DEMO_ORGANIZER)[0][0]
        self.assertLessEqual(count, 50)

    def sample_session(self, headers):
        org = self.client.get("/api/me/orgs", headers=headers).json[0]["id"]
        sprints = self.client.get(f"/api/orgs/{org}/sprints", headers=headers).json
        for sprint in sprints:
            for session in self.client.get(f"/api/sprints/{sprint['id']}/sessions", headers=headers).json:
                if session["published"] and not session["cancel_reason"] and session["starts"] > time.time():
                    return org, sprint, session
        self.fail("no published sample session")

    def test_demo_organizer_cannot_change_what_students_see(self):
        self.provision()
        headers = self.enter()
        org, sprint, session = self.sample_session(headers)
        cancel = self.client.post(f"/api/sessions/{session['id']}/cancel", headers=headers, json={"reason": "uji"})
        self.assertEqual(cancel.status_code, 403)
        profile = self.client.put(f"/api/orgs/{org}/profile", headers=headers,
                                  json={"name": "Dibajak", "join_url": "https://example.com"})
        self.assertEqual(profile.status_code, 403)
        team = self.client.put(f"/api/orgs/{org}/team", headers=headers,
                               json={"email": "siapa@mahasiswa.itb.ac.id", "role": "staff"})
        self.assertEqual(team.status_code, 403)
        edit = self.client.put(f"/api/sprints/{sprint['id']}", headers=headers,
                               json={"title": "Dibajak", "activity": "x", "topic": "desain", "level": "all"})
        self.assertEqual(edit.status_code, 403)
        self.assertNotEqual(self.sql("select title from sprints where id=?", sprint["id"])[0][0], "Dibajak")
        self.assertEqual(self.sql("select published from sessions where id=?", session["id"])[0][0], 1)

    def test_demo_organizer_can_prepare_drafts_but_not_publish_them(self):
        self.provision()
        headers = self.enter()
        org = self.client.get("/api/me/orgs", headers=headers).json[0]["id"]
        made = self.client.post(f"/api/orgs/{org}/sprints", headers=headers,
                                json={"title": "Draf uji", "activity": "Coba coba", "topic": "desain", "level": "all"})
        self.assertEqual(made.status_code, 201)
        starts = int(time.time()) + 86400
        draft = self.client.post(f"/api/sprints/{made.json['id']}/sessions", headers=headers,
                                 json={"starts": starts, "ends": starts + 3600, "capacity": 5, "location": "Ganesha", "facilitator": "Tim"})
        self.assertEqual(draft.status_code, 201)
        publish = self.client.post(f"/api/sessions/{draft.json['id']}/publish", headers=headers)
        self.assertEqual(publish.status_code, 403)
        self.assertEqual(self.client.delete(f"/api/sessions/{draft.json['id']}", headers=headers).status_code, 204)

    def test_participant_emails_are_masked_for_the_demo_organizer(self):
        self.provision()
        headers = self.enter()
        _, _, session = self.sample_session(headers)
        with app.app_context():
            uid = db().execute("insert into users(email,password) values ('rahasia@mahasiswa.itb.ac.id','x') returning id").fetchone()["id"]
            db().execute("insert into bookings(session_id,user_id) values (?,?)", (session["id"], uid))
            db().commit()
        people = self.client.get(f"/api/sessions/{session['id']}/participants", headers=headers).json
        emails = [p["email"] for p in people]
        self.assertIn("r***@mahasiswa.itb.ac.id", emails)
        self.assertNotIn("rahasia@mahasiswa.itb.ac.id", emails)

    def test_pages_offer_the_demo_button_and_the_tour(self):
        for page, script in (("/dashboard", "dashboard.js"), ("/dashboard/roster", "roster.js")):
            html = self.client.get(page).get_data(as_text=True)
            self.assertIn('id="demoLogin"', html)
            self.assertIn('id="tourBtn"', html)
            code = self.client.get("/assets/" + script).get_data(as_text=True)
            self.assertIn("/api/".replace("/api/", "") + "auth/demo", code)
            self.assertIn('from "/assets/tour.js"', code)
        self.assertEqual(self.client.get("/assets/tour.js").status_code, 200)

    def test_mask_email(self):
        self.assertEqual(mask_email("danar@mahasiswa.itb.ac.id"), "d***@mahasiswa.itb.ac.id")
        self.assertEqual(mask_email("tanpa-at"), "***")


if __name__ == "__main__":
    unittest.main()
