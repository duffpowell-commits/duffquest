#!/usr/bin/env bash
# WRR-QA-001 step 4: stage a QA BUILD project in a NEW directory: prepare_qa.sh, then (staged copy only) main scene
# -> qa_main.tscn, own name + user dir, own package id com.duffpowell.duffquest.wrrqa, custom feature "wrr_qa".
# Unsigned (package/signed=false). Never the keystone, never a key. partial QA, not full-day play.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
if [ "$#" -ne 1 ] || [[ "$1" != /* ]] || [ -e "$1" ]; then echo 'usage: make_qa_build.sh /absolute/new/project-directory' >&2; exit 2; fi
bash tools/after_work/qa/prepare_qa.sh "$1"
python3 - "$1" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
f = p / 'project.godot'; s = f.read_text()
for old, new in [('run/main_scene="res://day_scene.tscn"', 'run/main_scene="res://tools/after_work/qa/qa_main.tscn"'),
                 ('config/name="WRR Full Day Preview"', 'config/name="WRR QA"'),
                 ('config/custom_user_dir_name="godot/app_userdata/WRR Full Day Preview"', 'config/custom_user_dir_name="godot/app_userdata/WRR QA"')]:
    assert s.count(old) == 1, old; s = s.replace(old, new)
f.write_text(s)
f = p / 'export_presets.cfg'; s = f.read_text()
for old, new in [('package/unique_name="com.duffpowell.duffquest.fulldaypreview"', 'package/unique_name="com.duffpowell.duffquest.wrrqa"'),
                 ('package/name="WRR Full Day Preview"', 'package/name="WRR QA"')]:
    assert s.count(old) == 1, old; s = s.replace(old, new)
assert s.count('package/signed=false') == 1, 'QA build must stay unsigned'
assert s.count('custom_features=') == 0
s = s.replace('platform="Android"\n', 'platform="Android"\ncustom_features="wrr_qa"\n').replace('platform="Linux"\n', 'platform="Linux"\ncustom_features="wrr_qa"\n')
assert s.count('custom_features="wrr_qa"') == 2
f.write_text(s)
PY
grep -Fx 'package/unique_name="com.duffpowell.duffquest.wrrqa"' "$1/export_presets.cfg"
grep -Fx 'package/signed=false' "$1/export_presets.cfg"
