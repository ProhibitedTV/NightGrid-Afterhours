#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
python=/root/.local/share/nightgrid-python/bin/python3
[[ -x "$python" ]] || python=python3
if [[ "$#" == 1 && "$1" == --list ]]; then
  exec "$python" tools/asset_refinement/local_llm_pilot.py --list
fi
[[ "$EUID" == 0 ]] || { echo "Use WSL root" >&2; exit 2; }
if [[ -f tools/asset_refinement/anubis_nas.sh ]]; then
  source tools/asset_refinement/anubis_nas.sh
  ensure_anubis_nas
else
  mountpoint -q /mnt/z || { echo "NAS not mounted" >&2; exit 2; }
fi
home="${ANUBIS_VISUAL_HOME:-/root/.local/share/nightgrid-visual-py311}"
[[ -d "$home" ]] || { echo "Existing factory home required" >&2; exit 2; }
exec 7>>"$home/production-dispatch.lock"
flock -n 7 || { echo "Production already active" >&2; exit 2; }
exec 8>>"$home/factory.lock"
flock -n 8 || { echo "Factory already active" >&2; exit 2; }
exec 9>>"$home/run.lock"
flock -n 9 || { echo "Visual worker already active" >&2; exit 2; }
mkdir -p "$home/guard-logs"
exec "$python" tools/asset_refinement/resource_guard.py --log "$home/guard-logs/llm-pilot.jsonl" --unique-log --require-gpu -- "$python" tools/asset_refinement/local_llm_pilot.py "$@"
