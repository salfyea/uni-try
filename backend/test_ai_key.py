import unittest
from unittest.mock import patch

import llm

EMPTY = {"LLM_API_KEY": "", "LLM_MODEL": "", "LLM_BASE_URL": "", "GEMINI_API_KEY": ""}


class GeminiKeyTest(unittest.TestCase):
    def credentials(self, **env):
        with patch.dict("os.environ", {**EMPTY, **env}):
            return llm.credentials()

    def test_a_gemini_key_alone_is_enough(self):
        with patch.dict("os.environ", {**EMPTY, "GEMINI_API_KEY": "g"}), \
                patch("llm._post", return_value=('{"ok": 1}', {})) as post:
            self.assertEqual(llm.complete_json("s", "u", lambda data: data), {"ok": 1})
        url, payload, key = post.call_args.args[:3]
        self.assertEqual((url, payload["model"], key),
                         (llm.DEFAULT_BASE_URL + "chat/completions", llm.DEFAULT_MODEL, "g"))

    def test_explicit_settings_win(self):
        self.assertEqual(self.credentials(GEMINI_API_KEY="g", LLM_API_KEY="k", LLM_MODEL="m"), ("k", "m"))

    def test_the_gemini_key_never_goes_to_another_provider(self):
        self.assertEqual(self.credentials(GEMINI_API_KEY="g", LLM_BASE_URL="https://other.example/v1"), ("", ""))

    def test_no_key_means_the_rule_based_version(self):
        with patch.dict("os.environ", EMPTY), self.assertRaises(llm.LLMUnavailable):
            llm.complete_json("s", "u", lambda data: data)


if __name__ == "__main__":
    unittest.main()
