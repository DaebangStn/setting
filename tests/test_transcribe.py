"""The parts of `transcribe` that need no model: cutting, speakers, gaps, rendering."""
import importlib.machinery
import importlib.util
import os
import unittest
from pathlib import Path

SCRIPT = os.environ.get("TRANSCRIBE") or str(
    Path(__file__).resolve().parents[1] / "modules/extras/files/bin/transcribe")
loader = importlib.machinery.SourceFileLoader("transcribe", SCRIPT)
loader.path = SCRIPT
tr = importlib.util.module_from_spec(importlib.util.spec_from_loader("transcribe", loader))
loader.exec_module(tr)


class TranscribeTest(unittest.TestCase):
    def test_cuts_fall_in_the_longest_nearby_pause(self):
        speech = [(0, 270), (271, 299), (303, 590), (590.5, 700)]
        self.assertEqual(tr.cut_points(speech, 700), [301, 590.25])

    def test_short_or_pauseless_audio_is_not_cut(self):
        self.assertEqual(tr.cut_points([(0, 100)], 100), [])
        self.assertEqual(tr.cut_points([(0, 900)], 900), [])

    def test_a_segment_splits_where_the_speaker_changes(self):
        turns = [(0, 2, "1"), (2, 4, "2")]
        words = [(0.1, 0.9, " a"), (1.0, 2.2, " b"), (2.3, 3.0, " c"), (4.5, 4.8, " d")]
        self.assertEqual(tr.by_speaker(words, turns),
                         [tr.Line(0.1, 2.2, " a b", "1"), tr.Line(2.3, 4.8, " c d", "2")])

    def test_speech_without_text_is_found(self):
        lines = [tr.Line(0, 10, "x"), tr.Line(45, 60, "y")]
        self.assertEqual(tr.untranscribed([(0, 60), (70, 75)], lines), [(10, 45)])
        self.assertEqual(tr.untranscribed([(0, 60)], [tr.Line(0, 60, "x")]), [])
        self.assertEqual(tr.untranscribed([(0, 20)], []), [(0, 20)])
        self.assertEqual(tr.untranscribed([(0, 6), (6.5, 12), (15, 20)], []), [(0, 12)])

    def test_render(self):
        lines = [tr.Line(1, 2.5, " 네", "1")]
        self.assertEqual(tr.render(lines, "stamped", "ko"), "[00:00:01.000 - 00:00:02.500] 화자 1: 네\n")
        self.assertEqual(tr.render(lines, "srt", "en", 7), "7\n00:00:01,000 --> 00:00:02,500\nSpeaker 1: 네\n\n")
        self.assertEqual(tr.render([tr.Line(1, 2, " hi")], "text", "en"), "hi\n")


if __name__ == "__main__":
    unittest.main()
