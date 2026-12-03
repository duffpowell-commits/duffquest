#!/usr/bin/env bash
# WRR-QA-001 step 4: prove release artifacts carry no QA code/fixtures/hooks and release templates refuse scenarios.
#  1. Root presets "Web" and "Android" (production) -> --export-pack -> list: zero QA files.
#  2. WRR full-day preview stage (prepare_full_day.sh, the release candidate) "Android" -> --export-pack: zero QA files.
#  3. QA build stage "Android" pack: QA files present (sanity: the lister sees them when they are there).
#  4. QA build exported with the Linux RELEASE template, without the wrr_qa feature -> run -> must print QA_REFUSED;
#     with wrr_qa -> QA_BUILD. Unsigned; no key. Writes only under OUT. partial QA, not full-day play.
#   bash tools/after_work/qa/check_release_excludes.sh /abs/new/out
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
out="$1"; if [[ "$out" != /* ]] || [ -e "$out" ]; then echo 'usage: check_release_excludes.sh /abs/new/out' >&2; exit 2; fi
mkdir -p "$out"; here="$PWD"; list="python3 $here/tools/after_work/qa/list_pck.py"
QA_RE='after_work/qa/|qa_day|scenario\.gd|scene_loader|qa_overlay|qa_main|input_log|bug_report|replay\.gd|grill_mid|next_morning\.json|bedtime\.json|build_info'
fail=0
git worktree add --detach "$out/root" HEAD >/dev/null
trap 'git -C "$here" worktree remove --force "$out/root" >/dev/null 2>&1 || true' EXIT
godot --headless --path "$out/root" --import > "$out/root-import.log" 2>&1 || true
for p in Web Android; do
  godot --headless --path "$out/root" --export-pack "$p" "$out/root-$p.pck" > "$out/root-$p.log" 2>&1 || true
  $list "$out/root-$p.pck" > "$out/root-$p.txt"; n=$(grep -cE "$QA_RE" "$out/root-$p.txt" || true)
  echo "PACK root/$p: $(head -1 "$out/root-$p.txt" | cut -c3-); QA files: $n"; [ "$n" = 0 ] || fail=1
done
bash tools/after_work/prepare_full_day.sh "$out/preview" > /dev/null
godot --headless --path "$out/preview" --import > "$out/preview-import.log" 2>&1 || true
godot --headless --path "$out/preview" --export-pack Android "$out/preview.pck" > "$out/preview-pack.log" 2>&1 || true
$list "$out/preview.pck" > "$out/preview.txt"; n=$(grep -cE "$QA_RE" "$out/preview.txt" || true)
echo "PACK wrr-preview/Android: $(head -1 "$out/preview.txt" | cut -c3-); QA files: $n"; [ "$n" = 0 ] || fail=1
bash tools/after_work/qa/make_qa_build.sh "$out/qa" > /dev/null
godot --headless --path "$out/qa" --import > "$out/qa-import.log" 2>&1 || true
godot --headless --path "$out/qa" --export-pack Android "$out/qa.pck" > "$out/qa-pack.log" 2>&1 || true
$list "$out/qa.pck" > "$out/qa.txt"; n=$(grep -cE "$QA_RE" "$out/qa.txt" || true)
echo "PACK qa-build/Android (sanity, must be > 0): QA files: $n"; [ "$n" -gt 0 ] || fail=1
godot --headless --path "$out/qa" --export-release Linux "$out/qa-wrr_qa.x86_64" > "$out/qa-linux.log" 2>&1 || true
sed -i '/^custom_features="wrr_qa"$/d' "$out/qa/export_presets.cfg"
godot --headless --path "$out/qa" --export-release Linux "$out/qa-release-nofeature.x86_64" > "$out/qa-linux-nofeature.log" 2>&1 || true
for b in qa-release-nofeature qa-wrr_qa; do
  if [ ! -x "$out/$b.x86_64" ]; then echo "EXPORT $b: missing"; fail=1; continue; fi
  XDG_DATA_HOME="$(mktemp -d)" timeout 120 "$out/$b.x86_64" --headless --quit-after 240 > "$out/$b-run.log" 2>&1 || true
  echo "RUN $b: $(grep -oE 'QA_(REFUSED|BUILD)[^;]*' "$out/$b-run.log" | head -1)"
done
grep -q QA_REFUSED "$out/qa-release-nofeature-run.log" || fail=1
grep -q 'QA_BUILD: wrr_qa on' "$out/qa-wrr_qa-run.log" || fail=1
echo "RELEASE_EXCLUDES $([ $fail = 0 ] && echo PASS || echo FAIL) (partial QA, not full-day play)"
exit $fail
