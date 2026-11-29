import json
import unittest
from pathlib import Path

from trial import STAGES, validate_lesson

ROOT = Path(__file__).parent
LESSONS = json.loads((ROOT / "data/trial/lessons.json").read_text("utf-8"))


class TrialContentTest(unittest.TestCase):
    def test_every_lesson_is_valid_and_matches_the_bundled_copy(self):
        bundled = json.loads((ROOT.parent / "mobile/assets/trial/lessons.json").read_text("utf-8"))
        for lesson, copy in zip(LESSONS, bundled, strict=True):
            validate_lesson(lesson)
            self.assertEqual(lesson["steps"], copy["steps"], lesson["slug"])

    def test_the_ui_lesson_uses_every_stage(self):
        self.assertEqual(tuple(s["stage"]["kind"] for s in LESSONS[0]["steps"] if "stage" in s), STAGES)

    def test_a_broken_stage_is_rejected(self):
        for stage in ({"kind": "hologram", "title": "a", "task": "b", "tip": "c"},
                      {"kind": "sun", "title": "a", "task": "b"}, "sun"):
            lesson = json.loads(json.dumps(LESSONS[0]))
            lesson["steps"][0]["stage"] = stage
            with self.assertRaises(ValueError):
                validate_lesson(lesson)


if __name__ == "__main__":
    unittest.main()
