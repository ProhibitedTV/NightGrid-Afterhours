#!/usr/bin/env bash
set -euo pipefail
[[ $# == 1 || ( $# == 2 && "$2" == "--status" ) ]] || { echo "Pass a WSL path to queue JSON and optional --status"; exit 2; }
source "$(dirname "$0")/anubis_nas.sh"
ensure_anubis_nas
root=/mnt/z/NightGrid-Afterhours/Visual
[[ -d "$root" ]] || { echo "NAS library missing"; exit 2; }
python=/root/.local/share/nightgrid-python/bin/python3
[[ -x "$python" ]] || python=python3
exec "$python" "$(dirname "$0")/batch_queue.py" "$1" --root "$root/FactoryQueues" "${@:2}"
