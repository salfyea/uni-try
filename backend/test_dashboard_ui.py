import re
import unittest

from app import app


class DashboardPages(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()

    def text(self, path):
        with self.client.get(path) as response:
            return response.get_data(as_text=True)

    def test_pages_use_the_shared_stylesheet_and_no_inline_styles_or_scripts(self):
        for url in ("/dashboard", "/dashboard/roster"):
            page = self.client.get(url)
            html = page.get_data(as_text=True)
            self.assertEqual(page.status_code, 200, url)
            self.assertIn("/assets/dashboard.css", html)
            self.assertNotIn("<style", html)
            self.assertNotIn("onclick=", html)
            # Only the module script from our own origin.
            self.assertEqual(re.findall(r"<script[^>]*>", html), ['<script type="module" src="/assets/' + ("dashboard" if url == "/dashboard" else "roster") + '.js">'])

    def test_booth_section_is_present_but_starts_hidden_and_has_no_inline_handlers(self):
        html = self.text("/dashboard")
        self.assertRegex(html, r'<section id="booths"[^>]*\bhidden\b')
        for needed in ("boothPick", "boothQr", "leadList"):
            self.assertIn(f'id="{needed}"', html)
        script = self.text("/assets/dashboard.js")
        self.assertIn('api("booths/" + id + "/qr")', script)
        self.assertNotIn("innerHTML", script)

    def test_content_security_policy_stays_strict(self):
        policy = self.client.get("/dashboard").headers["Content-Security-Policy"]
        self.assertIn("default-src 'self'", policy)
        self.assertIn("script-src 'self';", policy)
        self.assertIn("frame-ancestors 'none'", policy)
        self.assertNotIn("fonts.googleapis", policy)

    def test_assets_are_served_from_our_own_origin(self):
        for path in (
            "/assets/dashboard.css", "/assets/dashboard.js", "/assets/roster.js", "/assets/tri.svg", "/assets/tri-happy.svg",
            "/assets/fonts/Geist.ttf", "/assets/fonts/PixelifySans.ttf", "/assets/fonts/Silkscreen-Regular.ttf",
        ):
            with self.client.get(path) as response:
                self.assertEqual(response.status_code, 200, path)
        css = self.text("/assets/dashboard.css")
        self.assertNotIn("http://", css)
        self.assertNotIn("https://", css)

    def test_dashboard_no_longer_offers_sso(self):
        html = self.text("/dashboard")
        self.assertNotIn("sso", html.lower())
        self.assertNotIn("Akun ITB", html)

    def test_every_element_the_scripts_look_up_exists(self):
        for url, script in (("/dashboard", "dashboard.js"), ("/dashboard/roster", "roster.js")):
            html = self.text(url)
            source = self.text("/assets/" + script)
            ids = set(re.findall(r'el\("([A-Za-z]+)"\)', source)) | set(re.findall(r'bind\("([A-Za-z]+)"', source))
            missing = sorted(i for i in ids if f'id="{i}"' not in html)
            self.assertEqual(missing, [], f"{script}: id tidak ada di {url}")


if __name__ == "__main__":
    unittest.main()
