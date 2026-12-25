#!/usr/bin/env python3
"""Offline check: no workflow here uploads to itch.io, and preview builds stay off main.

https://3-eyedfox.itch.io/duff-quest is Wash, Rinse, Regret's page now. This repo's build used to push
the 2D game there on every main build. Duff turned that off on Dec 24, 2026.
"""
from pathlib import Path
import re
import unittest

FOLDER = Path(__file__).resolve().parents[1] / ".github/workflows"
BUILD = (FOLDER / "build.yml").read_text()
# butler is the only tool that sends files to itch: its download, a push, or the page as a push target.
UPLOAD = re.compile(r"broth\.itch\.zone|butler\s+push|[\"' ](3-eyedfox|dufftkyosht)/duff-quest|ship_itch\.sh")


class ItchTest(unittest.TestCase):
    def test_nothing_uploads_to_itch(self):
        files = sorted(FOLDER.glob("*.y*ml"))
        self.assertIn("build.yml", [f.name for f in files])
        found = [f"{f.name}:{n}: {line.strip()}" for f in files
                 for n, line in enumerate(f.read_text().splitlines(), 1) if UPLOAD.search(line)]
        self.assertEqual(found, [])

    def test_the_check_sees_an_upload(self):
        for line in ("curl -sSL -o butler.zip https://broth.itch.zone/butler/linux-amd64/LATEST/archive/default",
                     './butler/butler push build/web "$target:html"', 'target="3-eyedfox/duff-quest"',
                     "tools/ship_itch.sh"):
            with self.subTest(line=line):
                self.assertTrue(UPLOAD.search(line))

    def test_preview_guards(self):
        guards = [line for line in BUILD.splitlines() if "if: github.event_name == 'push'" in line
                  and "refs/heads/main" in line and "candidate/full-day-loop-recovered" in line]
        self.assertEqual(len(guards), 2)
        for guard in guards:
            self.assertIn("github.ref != 'refs/heads/fix/wrr-release-plumbing'", guard)


if __name__ == "__main__":
    unittest.main()
