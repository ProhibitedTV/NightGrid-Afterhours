#!/usr/bin/env bash
# Prepare exactly one immutable paired benchmark. Existing output is not replaced.
set -euo pipefail
cd "$(dirname "$0")/../.."
source tools/asset_refinement/anubis_nas.sh
ensure_anubis_nas
home="${ANUBIS_VISUAL_HOME:-/root/.local/share/nightgrid-visual-py311}"
python="$home/image/bin/python"
[[ -x "$python" ]] || { echo "Existing Anubis image environment required; no install attempted" >&2; exit 2; }
exec 7>>"$home/production-dispatch.lock"
flock -n 7 || { echo "Production already active" >&2; exit 2; }
exec 8>>"$home/factory.lock"
flock -n 8 || { echo "Factory already active" >&2; exit 2; }
exec 9>>"$home/run.lock"
flock -n 9 || { echo "Visual worker already active" >&2; exit 2; }
exec "$python" tools/asset_refinement/neural_pilot_inputs.py --library /mnt/z/NightGrid-Afterhours/Visual --out /mnt/z/NightGrid-Afterhours/Visual/Gen2/neural-paired-001
