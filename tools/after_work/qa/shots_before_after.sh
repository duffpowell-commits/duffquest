#!/usr/bin/env bash
# WRR-QA-001 step 3c: before/after screenshots of the same scenes. BEFORE = a git ref (default: the frozen WRR
# base), AFTER = this checkout. Both are staged with this checkout's QA folder (capture tools + fixtures only),
# captured at 390x844 and 844x390, normal and high contrast, then compared. Writes only under OUT. Baselines are
# never rewritten: a person reviews before/after/diff images. partial QA, not full-day play.
#   bash tools/after_work/qa/shots_before_after.sh /abs/out [before-ref]
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
out="$1"; ref="${2:-e1f96ac99f997d8eeab689f1e5d9002418a2b9d5}"
if [[ "$out" != /* ]] || [ -e "$out" ]; then echo 'usage: shots_before_after.sh /abs/new/out [before-ref]' >&2; exit 2; fi
mkdir -p "$out"; here="$PWD"; wt="$out/before-src"
git worktree add --detach "$wt" "$ref" >/dev/null
trap 'git -C "$here" worktree remove --force "$wt" >/dev/null 2>&1 || true' EXIT
rm -rf "$wt/tools/after_work/qa"; cp -a tools/after_work/qa "$wt/tools/after_work/qa"
(cd "$wt" && bash tools/after_work/qa/prepare_qa.sh "$out/before")
bash tools/after_work/qa/prepare_qa.sh "$out/after"
for side in before after; do
  godot --headless --path "$out/$side" --import > "$out/$side-import.log" 2>&1 || true
  for r in 390x844 844x390; do
    XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a godot --path "$out/$side" --rendering-driver opengl3 --audio-driver Dummy \
      --resolution "$r" --fixed-fps 60 --script res://tools/after_work/qa/capture_shots.gd -- "$out/shots-$side" > "$out/$side-$r.log" 2>&1
    grep -E '^SHOTS' "$out/$side-$r.log"
  done
done
python3 tools/after_work/qa/compare_shots.py "$out/shots-before" "$out/shots-after" --out "$out/compare"
