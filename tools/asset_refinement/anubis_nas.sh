#!/usr/bin/env bash
# Shared foreground WSL mount recovery. Never write to the local fallback or
# unmount an existing filesystem. Windows credentials remain in Windows.
ensure_anubis_nas() {
  local source
  if ! mountpoint -q /mnt/z; then
    if [[ "$EUID" != 0 ]]; then
      echo "NAS missing; run the Windows launcher as WSL root" >&2
      return 2
    fi
    mkdir -p /mnt/z || return 2
    # Prefer the operator's persistent fstab configuration; fall back to the
    # existing Windows mapping when fstab has no usable entry.
    timeout -k 5s 20s mount /mnt/z >/dev/null 2>&1 || true
    if ! mountpoint -q /mnt/z; then
      timeout -k 5s 20s mount -t drvfs Z: /mnt/z || {
        echo "NAS mount failed; reconnect Windows Z: in the same Windows session" >&2
        return 2
      }
    fi
  fi
  mountpoint -q /mnt/z || { echo "NAS mount unavailable" >&2; return 2; }
  source=$(findmnt -rn -M /mnt/z -o SOURCE) || return 2
  case "$source" in
    Z:|z:|'Z:\'|'z:\') ;;
    *) echo "Unexpected /mnt/z mount source: $source; refusing writes" >&2; return 2 ;;
  esac
  timeout -k 5s 15s test -d /mnt/z/NightGrid-Afterhours/Visual || {
    echo "Mounted Z: does not expose the NightGrid Visual library" >&2
    return 2
  }
  mountpoint -q /mnt/z || { echo "NAS mount lost" >&2; return 2; }
}
