import re
import unittest
from pathlib import Path

from app import app

ASSETS = Path(__file__).parent / "public" / "assets"


class LandingPage(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.html = self.client.get("/").get_data(as_text=True)

    def test_it_renders_and_keeps_the_team_credit_and_disclaimer(self):
        self.assertEqual(self.client.get("/").status_code, 200)
        self.assertIn("Coba dulu,", self.html)
        self.assertIn("bukan layanan resmi ITB", self.html)
        self.assertIn("proyek tim Negara Kita Darurat!", self.html)

    def test_every_local_asset_it_references_exists(self):
        refs = re.findall(r'(?:href|src)="(/assets/[^"?#]+)', self.html)
        self.assertTrue(refs)
        for ref in refs:
            self.assertTrue((ASSETS / ref.removeprefix("/assets/")).exists(), ref)
            self.assertEqual(self.client.get(ref).status_code, 200, ref)

    def test_no_inline_script_or_style_and_no_third_party_hosts(self):
        self.assertEqual(re.findall(r"<script[^>]*>", self.html), ['<script type="module" src="/assets/landing.js?v=4">'])
        self.assertNotIn("<style", self.html)
        self.assertNotIn("onclick=", self.html)
        hosts = set(re.findall(r'(?:href|src)="https?://([^/"]+)', self.html))
        self.assertEqual(hosts, set())  # font dan gambar semuanya dari origin sendiri

    def test_both_audiences_have_a_way_in(self):
        self.assertIn('href="/app/"', self.html)
        self.assertIn('href="/dashboard"', self.html)
        for path in ("/app/", "/dashboard"):
            self.assertIn(self.client.get(path).status_code, (200, 301, 302, 308), path)

    def test_headings_and_landmarks_for_accessibility(self):
        self.assertEqual(self.html.count("<h1"), 1)
        self.assertIn('<main id="isi">', self.html)
        self.assertIn('class="skip"', self.html)
        # Adegan dan hiasan tidak dibacakan pembaca layar.
        self.assertIn('<canvas id="scene" aria-hidden="true">', self.html)
        self.assertNotRegex(self.html, r"<img(?![^>]*alt=)")

    def test_claims_stay_honest_no_invented_numbers(self):
        # Halaman ini tidak boleh memasang angka pengguna atau pencapaian yang tidak ada.
        self.assertNotRegex(self.html, r"\d[\d.,]*\s*(?:\+|ribu|juta)?\s*(?:mahasiswa|pengguna|unit)\b(?!\s*(?:yang|,|\.))")
        self.assertIn("Contoh tampilan dashboard", self.html)

    def test_unreleased_features_are_labelled_as_coming_soon(self):
        # Fitur yang belum rilis hanya boleh tampil sebagai "Segera", bukan sebagai isi aplikasi.
        section = self.html.split('id="segera"')[1].split("</section>")[0]
        for name in ("Tri Quest", "Trial Class", "Persona Kampus", "Peta Jalur"):
            self.assertIn(name, section)
        self.assertEqual(section.count('class="tag">Segera<'), 4)
        self.assertIn("bukan diagnosis", section)
        self.assertIn("Belum tersedia", section)
        live = self.html.split('id="isi-app"')[1].split("</section>")[0]
        for name in ("Tri Quest", "Trial Class", "Persona Kampus", "Peta Jalur"):
            self.assertNotIn(name, live)

    def test_new_sections_exist_and_internal_links_resolve(self):
        for anchor in ("kenapa", "lihat", "sehari", "isi-app", "cara-kerja", "segera", "untuk-unit", "data", "tanya", "atas"):
            self.assertIn(f'id="{anchor}"', self.html)
        for target in set(re.findall(r'href="#([^"]+)"', self.html)):
            self.assertIn(f'id="{target}"', self.html, target)
        self.assertGreaterEqual(self.html.count("<details>"), 6)
        # Contoh di mockup harus diberi tanda contoh.
        self.assertIn("Build Your First AI Mini-Project (contoh)", self.html)
        self.assertIn("Redesign a Campus App Screen (contoh)", self.html)
        self.assertIn("Contoh tampilan", self.html)

    def test_night_scene_stays_blue_in_the_script_and_the_styles(self):
        script = (ASSETS / "landing.js").read_text(encoding="utf-8")
        night = script.split("night: {")[1].split("},")[0]
        self.assertIn('theme: "#0a1030"', night)
        self.assertIn('sky: ["#070d2b", "#26407a"]', night)
        css = (ASSETS / "landing.css").read_text(encoding="utf-8")
        self.assertIn('body[data-time="night"] { --hero-ink: #eef1ff; --hero-muted: #b9c6f2;', css)
        self.assertIn('body[data-time="night"] .hero { background: #0a1030; }', css)

    def test_hero_reassures_and_the_mascot_is_a_real_button(self):
        hero = self.html.split('id="atas"')[1].split("</main>")[0].split('<div class="wrap">')[0]
        self.assertIn('class="assure"', hero)
        for promise in ("Tanpa seleksi", "Tanpa komitmen di awal", "Berhenti kapan saja"):
            self.assertIn(promise, hero)
        self.assertIn('<button class="mascot-btn" id="mascotBtn" type="button" aria-label=', hero)
        self.assertIn('id="triSays"', hero)

    def test_interest_picker_updates_a_labelled_example(self):
        self.assertEqual(self.html.count('class="pick-btn"'), 4)
        self.assertIn('aria-pressed="true"', self.html)
        self.assertIn('id="pickLive" aria-live="polite"', self.html)
        script = (ASSETS / "landing.js").read_text(encoding="utf-8")
        titles = re.findall(r'title: "([^"]+)"', script)
        self.assertGreaterEqual(len(titles), 4)
        for title in titles:
            self.assertTrue(title.endswith("(contoh)"), title)

    def test_steps_show_effort_and_the_floating_cta_is_hidden_from_assistive_tech_until_shown(self):
        steps = self.html.split('class="steps')[1].split("</section>")[0]
        self.assertEqual(steps.count('class="step-time"'), 4)
        self.assertIn('id="stickyCta" href="/app/" tabindex="-1" aria-hidden="true"', self.html)

    def test_muted_headline_text_keeps_enough_contrast(self):
        css = (ASSETS / "landing.css").read_text(encoding="utf-8")
        self.assertNotIn("#9aa299", css)

    def test_script_has_reduced_motion_and_no_external_calls(self):
        script = (ASSETS / "landing.js").read_text(encoding="utf-8")
        self.assertIn("prefers-reduced-motion", script)
        self.assertNotIn("fetch(", script)
        self.assertNotIn("innerHTML", script)
        self.assertNotRegex(script, r"https?://")


if __name__ == "__main__":
    unittest.main()
