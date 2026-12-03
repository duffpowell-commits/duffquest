#!/usr/bin/env bash
# WRR-QA-001: stage the full-day preview (unchanged prepare_full_day.sh) plus the QA folder, in a NEW directory.
# QA builds only. Never touches the repo's production files; partial QA, not full-day play.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
if [ "$#" -ne 1 ] || [[ "$1" != /* ]] || [ -e "$1" ]; then echo 'usage: prepare_qa.sh /absolute/new/project-directory' >&2; exit 2; fi
bash tools/after_work/prepare_full_day.sh "$1"
mkdir -p "$1/tools/after_work/qa"
cp -a tools/after_work/qa/. "$1/tools/after_work/qa/"
# Exact build SHA for local bug reports (QA stage only; never committed).
sha=$(git rev-parse HEAD); dirty=false; [ -n "$(git status --porcelain)" ] && dirty=true
printf '{"sha":"%s","dirty":%s}\n' "$sha" "$dirty" > "$1/tools/after_work/qa/build_info.json"
