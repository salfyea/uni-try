import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, db, digest
from demo_seed import SEEDS
from topics import TOPICS, choices, normalize_topic


class Vocabulary(unittest.TestCase):
    def test_names_and_aliases_map_to_one_slug_whatever_the_case_or_spacing(self):
        for raw in ("robotika", "Robotika", "  ROBOTIKA ", "robot", "Robotik", "drone", "UAV", "Mekatronika"):
            self.assertEqual(normalize_topic(raw), "robotika", raw)
        self.assertEqual(normalize_topic("AI"), "ai")
        self.assertEqual(normalize_topic("kecerdasan   buatan"), "ai")
        self.assertEqual(normalize_topic("Film dan media"), "film")
        self.assertEqual(normalize_topic("UI/UX"), "desain")

    def test_unknown_topics_are_kept_but_tidied(self):
        self.assertEqual(normalize_topic("  Origami   Jepang "), "Origami Jepang")
        self.assertEqual(normalize_topic(""), "")
        self.assertEqual(len(normalize_topic("x" * 500)), 200)

    def test_no_alias_points_at_two_topics(self):
        seen = {}
        for slug, (label, aliases) in TOPICS.items():
            for name in (slug, label, *aliases):
                owner = seen.setdefault(name.casefold(), slug)
                self.assertEqual(owner, slug, f"{name!r} dipakai oleh {owner} dan {slug}")

    def test_every_sample_topic_is_already_canonical(self):
        for seed in SEEDS:
            self.assertEqual(normalize_topic(seed["topic"]), seed["topic"], seed["title"])
            self.assertIn(seed["topic"], TOPICS)

    def test_choices_list_every_topic_once(self):
        listed = choices()
        self.assertEqual([c["slug"] for c in listed], list(TOPICS))
        self.assertTrue(all(c["label"] for c in listed))


class Routes(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "topics.sqlite"))
        self.patcher.start()
        assert app.test_cli_runner().invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()
        with app.app_context(), db() as conn:
            conn.execute("insert into users values (1,'owner@mahasiswa.itb.ac.id','')")
            conn.execute("insert into orgs values(1,'club',1)")
            conn.execute("insert into tokens values(?,?,?)", (digest("owner"), 1, int(time.time()) + 3600))
        self.headers = {"Authorization": "Bearer owner"}

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def topic_of(self, sprint):
        with app.app_context():
            return db().execute("select topic from sprints where id=?", (sprint,)).fetchone()[0]

    def payload(self, topic):
        return {"title": "t", "activity": "a", "topic": topic, "level": "all"}

    def test_creating_and_editing_a_sprint_normalizes_its_topic(self):
        created = self.client.post("/api/orgs/1/sprints", headers=self.headers, json=self.payload(" Robot "))
        self.assertEqual(created.status_code, 201)
        sprint = created.json["id"]
        self.assertEqual(self.topic_of(sprint), "robotika")
        edit = self.client.put(f"/api/sprints/{sprint}", headers=self.headers, json=self.payload("Startup"))
        self.assertEqual(edit.status_code, 204)
        self.assertEqual(self.topic_of(sprint), "kewirausahaan")
        other = self.client.post("/api/orgs/1/sprints", headers=self.headers, json=self.payload("Origami"))
        self.assertEqual(self.topic_of(other.json["id"]), "Origami")

    def test_an_empty_topic_is_still_rejected(self):
        response = self.client.post("/api/orgs/1/sprints", headers=self.headers, json=self.payload("   "))
        self.assertEqual(response.status_code, 400)

    def test_topics_endpoint_is_public_and_lists_the_vocabulary(self):
        response = self.client.get("/api/topics")
        self.assertEqual(response.status_code, 200)
        self.assertEqual([t["slug"] for t in response.json], list(TOPICS))

    def test_dashboard_offers_the_topics_as_suggestions(self):
        with self.client.get("/dashboard") as page:
            html = page.get_data(as_text=True)
        self.assertIn('list="topicChoices"', html)
        self.assertIn('<datalist id="topicChoices">', html)
        self.assertIn('<option value="robotika">Robotika</option>', html)

    def test_discovery_filter_accepts_any_name_of_the_topic(self):
        self.client.post("/api/orgs/1/sprints", headers=self.headers, json=self.payload("robot"))
        with app.app_context(), db() as conn:
            conn.execute("insert into sessions values(1,1,?,?,'lab','kai',5,1)", (int(time.time()) + 86400, int(time.time()) + 90000))
        for name in ("robotika", "Robot", "DRONE"):
            self.assertEqual(len(self.client.get("/api/sessions", query_string={"topic": name}).json), 1, name)
        self.assertEqual(len(self.client.get("/api/sessions", query_string={"topic": "musik"}).json), 0)


    def test_an_interest_written_with_another_name_still_matches_the_canonical_topic(self):
        self.assertEqual(app.test_cli_runner().invoke(args=["seed-itb-demo"]).exit_code, 0)
        with app.app_context(), db() as conn:
            conn.execute("insert into users values (50,'murid@mahasiswa.itb.ac.id','')")
            conn.execute("insert into tokens values(?,?,?)", (digest("murid"), 50, int(time.time()) + 3600))
        student = {"Authorization": "Bearer murid"}
        slots = [{"weekday": day, "part": part} for day in range(7) for part in ("pagi", "siang", "sore", "malam")]
        profile = {"interests": ["Robot", "Drone"], "goals": [], "format_prefs": [], "campus": "ganesha",
                   "experience_level": "beginner", "max_duration_min": 240, "slots": slots}
        self.assertEqual(self.client.put("/api/me/profile", headers=student, json=profile).status_code, 204)
        recommended = self.client.get("/api/me/recommendations", headers=student).json
        reasons = [reason for item in recommended for reason in item["reasons"]]
        self.assertTrue(any(reason == "Sesuai minatmu di robotika" for reason in reasons), reasons)


if __name__ == "__main__":
    unittest.main()
