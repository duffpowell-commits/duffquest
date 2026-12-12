#!/usr/bin/env bash
# WRR three-zone town preview (T-063): stage the frozen #264 full-day project, then add the walkable street and
# the Grocery, Seen Cafe and Club Cloud 9 interiors. Disposable copy only; production files are never touched.
#   bash tools/after_work/full_day/prepare_town.sh /absolute/new/project-directory
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
bash tools/after_work/prepare_full_day.sh "$1"
# Neighbourhood foundation (#231 c310fe61), ported as its own step: the street layout and its exterior kit.
cp spike_full3d/neighborhood/geography.gd "$1/nb_geography.gd"
cp spike_full3d/neighborhood/kit.gd "$1/nb_kit.gd"
cp spike_full3d/porch_daylight.gd "$1/porch_daylight.gd"
python3 - "$1" <<'PY_TOWN'
from pathlib import Path
import sys
p = Path(sys.argv[1])
d = p / 'day_scene.gd'; s = d.read_text()
old = '\tloop = Day.new()\n'
assert s.count(old) == 1; s = s.replace(old, '\tloop = make_loop()\n')
old = 'func _ready() -> void:\n'
assert s.count(old) == 1; s = s.replace(old, 'func make_loop(): return Day.new()\nfunc _ready() -> void:\n')
d.write_text(s)
f = p / 'project.godot'; s = f.read_text()
assert s.count('res://day_scene.tscn') == 1
s = s.replace('res://day_scene.tscn', 'res://town_scene.tscn').replace('WRR Full Day Preview', 'WRR Town Preview')
s = s.replace('config/features=PackedStringArray("4.7"', 'config/features=PackedStringArray("4.8"')
assert '"4.8"' in s
f.write_text(s)
e = p / 'export_presets.cfg'; s = e.read_text()
s = s.replace('WRR Full Day Preview', 'WRR Town Preview').replace('com.duffpowell.duffquest.fulldaypreview', 'com.duffpowell.duffquest.townpreview')
e.write_text(s)
PY_TOWN
