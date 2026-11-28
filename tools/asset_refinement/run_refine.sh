#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mountpoint -q /mnt/z || { mkdir -p /mnt/z; mount -t drvfs Z: /mnt/z; }
mountpoint -q /mnt/z
root=/mnt/z/NightGrid-Afterhours/Visual
input="${ANUBIS_VISUAL_OUT:-$root/visual-001}"
output="${ANUBIS_REFINED_OUT:-$root/refined-001}"
[[ -d "$input/candidates" ]] || { echo "Missing NAS candidate library"; exit 2; }
# Avoid a second installation of CUDA or neural models. Blender is CPU-only here.
command -v blender >/dev/null || { echo "Install Blender in Ubuntu first (sudo apt install blender python3-numpy)"; exit 2; }
if [[ $(command -v blender) == /usr/bin/blender ]]; then
  export PYTHONPATH=/usr/lib/python3/dist-packages
fi
reuse_args=()
if [[ -n "${ANUBIS_REUSE_REFINEMENT_SCRIPT_SHA:-}" ]]; then
  [[ "$ANUBIS_REUSE_REFINEMENT_SCRIPT_SHA" =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid refinement reuse SHA" >&2; exit 2; }
  reuse_args=(--reuse-script-sha "$ANUBIS_REUSE_REFINEMENT_SCRIPT_SHA")
fi
quarantine_args=()
if [[ -n "${ANUBIS_QUARANTINE_BATCH:-}" && "${ANUBIS_BATCH:-}" == "$ANUBIS_QUARANTINE_BATCH" ]]; then
  [[ -n "${ANUBIS_QUARANTINE_CANDIDATE:-}" ]] || { echo "Missing explicit quarantine candidate" >&2; exit 2; }
  quarantine_args=(--quarantine-budget-failure "$ANUBIS_QUARANTINE_CANDIDATE")
fi
exec blender -b -t 2 --python-use-system-env --python-exit-code 1 --python refine.py -- \
  --input "$input" --output "$output" "${reuse_args[@]}" "${quarantine_args[@]}" "$@"
