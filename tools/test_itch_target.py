#!/usr/bin/env python3
"""Offline regression for WRR's stable itch project selection and preview guards."""
import json
from pathlib import Path
import subprocess
import unittest

URL = "https://3-eyedfox.itch.io/duff-quest"
WORKFLOW = (Path(__file__).resolve().parents[1] / ".github/workflows/build.yml").read_text()
SELECT = next(line.strip() for line in WORKFLOW.splitlines() if line.strip().startswith("url=$(echo "))

class ReleasePlumbingTest(unittest.TestCase):
    def select(self, games, valid):
        payload = json.dumps(games) if not isinstance(games, str) else games
        run = subprocess.run(["bash", "-c", 'games="$1"\n' + SELECT + '\nprintf "%s" "$url"', "--", payload],
                             capture_output=True, text=True)
        self.assertEqual(run.returncode == 0, valid)
        if valid:
            self.assertEqual(run.stdout, URL)

    def test_renamed_project(self):
        self.select({"games": [{"title": "Wash, Rinse, Regret", "url": URL}]}, True)

    def test_title_does_not_matter(self):
        self.select({"games": [{"title": "Other Duff", "url": "https://elsewhere.itch.io/duff-quest"},
                               {"title": "Fork Around", "url": URL}]}, True)

    def test_refuse_ambiguous_or_wrong(self):
        for data in ({"games": []}, {"games": [{"url": URL}, {"url": URL}]},
                     {"games": [{"url": "https://elsewhere.itch.io/duff-quest"}]},
                     {"games": [{"url": "https://3-eyedfox.itch.io/other"}]}, "not json"):
            with self.subTest(data=data):
                self.select(data, False)

    def test_preview_guards(self):
        guards = [line for line in WORKFLOW.splitlines() if "if: github.event_name == 'push'" in line
                  and "refs/heads/main" in line and "candidate/full-day-loop-recovered" in line]
        self.assertEqual(len(guards), 2)
        for guard in guards:
            self.assertIn("github.ref != 'refs/heads/fix/wrr-release-plumbing'", guard)
        self.assertIn('target="3-eyedfox/duff-quest"', WORKFLOW)

if __name__ == "__main__":
    unittest.main()
