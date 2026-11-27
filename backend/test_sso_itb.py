import unittest
from sso_itb import (
    build_itb_cas_login_url,
    extract_itb_identity,
    is_itb_email,
    parse_itb_cas_xml,
)


class TestSsoItb(unittest.TestCase):
    def test_is_itb_email(self):
        self.assertTrue(is_itb_email("13521000@mahasiswa.itb.ac.id"))
        self.assertTrue(is_itb_email("18220001@mahasiswa.itb.ac.id"))
        self.assertTrue(is_itb_email("dosen@itb.ac.id"))
        self.assertTrue(is_itb_email("staf@stei.itb.ac.id"))

        self.assertFalse(is_itb_email("user@gmail.com"))
        self.assertFalse(is_itb_email("fake@itb.ac.id.attacker.com"))
        self.assertFalse(is_itb_email("itb.ac.id@fake.org"))

    def test_extract_itb_identity_from_nim(self):
        identity = extract_itb_identity("13521099")
        self.assertTrue(identity["is_itb"])
        self.assertTrue(identity["is_student"])
        self.assertEqual(identity["nim"], "13521099")
        self.assertEqual(identity["email"], "13521099@mahasiswa.itb.ac.id")
        self.assertEqual(identity["prodi"], "Teknik Informatika")

    def test_extract_itb_identity_from_student_email(self):
        identity = extract_itb_identity("18221050@mahasiswa.itb.ac.id", "Aisyah Putri")
        self.assertTrue(identity["is_itb"])
        self.assertTrue(identity["is_student"])
        self.assertEqual(identity["nim"], "18221050")
        self.assertEqual(identity["prodi"], "Sistem dan Teknologi Informasi")
        self.assertEqual(identity["name"], "Aisyah Putri")

    def test_extract_itb_identity_staff(self):
        identity = extract_itb_identity("prof.ahmad@itb.ac.id", "Prof. Ahmad")
        self.assertTrue(identity["is_itb"])
        self.assertTrue(identity["is_staff"])
        self.assertFalse(identity["is_student"])
        self.assertIsNone(identity["nim"])

    def test_build_itb_cas_login_url(self):
        url = build_itb_cas_login_url("https://unitry.itb.ac.id/api/auth/sso/itb/callback")
        self.assertTrue(url.startswith("https://login.itb.ac.id/cas/login?service="))
        self.assertIn("https%3A%2F%2Funitry.itb.ac.id", url)

    def test_parse_cas_xml_success(self):
        xml_success = """<cas:serviceResponse xmlns:cas="http://www.yale.edu/tp/cas">
            <cas:authenticationSuccess>
                <cas:user>13521099</cas:user>
                <cas:attributes>
                    <cas:mail>13521099@mahasiswa.itb.ac.id</cas:mail>
                    <cas:cn>Ahmad Fauzi</cas:cn>
                </cas:attributes>
            </cas:authenticationSuccess>
        </cas:serviceResponse>"""

        result = parse_itb_cas_xml(xml_success)
        self.assertIsNotNone(result)
        self.assertEqual(result["nim"], "13521099")
        self.assertEqual(result["email"], "13521099@mahasiswa.itb.ac.id")
        self.assertEqual(result["name"], "Ahmad Fauzi")
        self.assertEqual(result["prodi"], "Teknik Informatika")

    def test_parse_cas_xml_failure(self):
        xml_fail = """<cas:serviceResponse xmlns:cas="http://www.yale.edu/tp/cas">
            <cas:authenticationFailure code="INVALID_TICKET">
                Ticket 'ST-12345' not recognized
            </cas:authenticationFailure>
        </cas:serviceResponse>"""

        result = parse_itb_cas_xml(xml_fail)
        self.assertIsNone(result)


if __name__ == "__main__":
    unittest.main()
