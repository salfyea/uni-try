import unittest

from app import app


class ItbCatalogTest(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()

    def test_catalog_has_unique_entries_with_guides(self):
        response = self.client.get("/api/itb-catalog")
        self.assertEqual(response.status_code, 200)
        data = response.json
        entries = data["organizations"] + data["committees"]
        self.assertEqual(len(data["organizations"]), 162)
        self.assertEqual(len(data["committees"]), 17)
        self.assertEqual(len(data["onboarding_guides"]), 15)
        self.assertEqual(len({entry["id"] for entry in entries}), len(entries))
        for entry in entries:
            self.assertTrue(data["onboarding_guides"][entry["guide_id"]]["steps"])

    def test_search_and_recruitment_labels(self):
        result = self.client.get("/api/itb-catalog?q=AKSANTARA").json
        self.assertEqual(len(result["organizations"]), 1)
        self.assertEqual(len(result["onboarding_guides"]), 1)
        self.assertEqual(result["committees"], [])
        self.assertIn("Rekrutmen edisi ini sudah ditutup",
                      self.client.get("/direktori?q=TPKK").get_data(as_text=True))
        self.assertIn("Sumber profil perlu dikonfirmasi",
                      self.client.get("/direktori?q=180DC").get_data(as_text=True))
        self.assertIn("Tidak ada hasil",
                      self.client.get("/direktori?q=~tanpa-hasil~").get_data(as_text=True))
