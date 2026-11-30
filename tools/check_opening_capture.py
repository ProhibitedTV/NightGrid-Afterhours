#!/usr/bin/env python3
"""Verify native opening evidence integrity; never substitute for visual review."""
import argparse
import hashlib
import json
import math
import re
import struct
from pathlib import Path

NAMES = (
    "01-street-approach.png", "02-employee-access.png",
    "03-surveillance-ingress.png", "04-vestibule-turn.png",
    "05-aisle-track.png", "06-ip-security.png", "07-desk-04.png",
    "08-desk-approach.png", "09-desk-beat.png", "10-playable-handoff.png",
)
TIMES = (1.35, 3.7, 5.8, 7.75, 10.6, 14.35, 17., 18.35, 19.65, 20.5)
# Midpoints of the authored route; the straight aisle has nonzero boundary speed.
ROUTE = ((0,1.15,-10.635), (0,1.15,-8.95), (0,1.15,-7.9),
         (1.075,1.15,-6.85), (2.15,1.15,-3.9), (2.15,1.15,1.425),
         (3.325,1.15,3.8), (4.5,1.15,3.375), (4.5,1.15,2.95),
         (4.5,1.15,2.95))

def require(condition, reason):
    if not condition:
        raise ValueError(reason)

def number(value):
    return type(value) in (float, int) and math.isfinite(value)

def vector(value):
    return isinstance(value, list) and len(value) == 3 and all(map(number, value))

def verify(directory, revision, integrated=False):
    require(re.fullmatch(r"[0-9a-f]{40}", revision), "Expected full source commit SHA")
    data = json.loads((directory / "capture.json").read_text(encoding="utf-8"))
    require(data.get("source_revision") == revision, "Revision mismatch")
    require(data.get("renderer") == "forward_plus" and str(data.get("driver")).lower() == "vulkan", "Wrong renderer")
    adapter = str(data.get("adapter")).lower()
    require("nvidia" in adapter and "3060" in adapter, "Wrong native adapter")
    require(data.get("resolution") == [1920,1080], "Wrong capture dimensions")
    require(data.get("mode") == "storyboard-not-performance", "Wrong capture mode")
    require(number(data.get("timeline_step_seconds")) and abs(data["timeline_step_seconds"] - 1/30) < .00001, "Wrong timeline step")
    require(number(data.get("hour")) and 0 <= data["hour"] <= 24, "Missing capture hour")
    shots = data.get("shots")
    require(isinstance(shots, list) and len(shots) == len(NAMES), "Incomplete storyboard")
    require({p.name for p in directory.glob("*.png")} == set(NAMES), "Unexpected or missing image files")
    seen = set()
    for i, (shot, name) in enumerate(zip(shots, NAMES)):
        require(shot.get("file") == name, "Shot order mismatch")
        require(shot.get("width") == 1920 and shot.get("height") == 1080, name + ": metadata dimensions")
        file = directory / name
        require(not file.is_symlink(), name + ": unexpected symlink")
        raw = file.read_bytes()
        require(len(raw) >= 33 and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR", name + ": invalid PNG header")
        require(struct.unpack(">II", raw[16:24]) == (1920,1080), name + ": incorrect PNG dimensions")
        digest = hashlib.sha256(raw).hexdigest()
        require(digest == shot.get("sha256") and len(raw) == shot.get("bytes") and digest not in seen, name + ": missing, altered or duplicate image")
        seen.add(digest)
        require(number(shot.get("timeline_seconds")) and abs(shot["timeline_seconds"] - TIMES[i]) < .001, name + ": wrong timeline sample")
        require(vector(shot.get("actor_local")) and vector(shot.get("camera_local")), name + ": invalid actor or camera datum")
        require(math.dist(shot["actor_local"], ROUTE[i]) < .30, name + ": actor outside expected route")
        require(shot.get("gate_open") is (i == 2), name + ": wrong access state")
        require(shot.get("arrival_active") is (i < 9) and shot.get("input_blocked") is (i < 9), name + ": input/cinematic state mismatch")
        fov = shot.get("camera_fov")
        require(number(fov) and (abs(fov - (76 if i == 2 else 60)) < .01 if i < 9 else 40 <= fov <= 100), name + ": camera FOV mismatch")
        if integrated:
            gate = shot.get("gate_fraction")
            speed = shot.get("walk_speed_mps")
            require(number(gate) and abs(gate - float(i == 2)) < .001, name + ": gate presentation mismatch")
            require(number(speed) and 0 <= speed <= 1.9, name + ": invalid walk speed")
            require((speed < .001) if i in (1,8,9) else (speed > .1), name + ": wrong gait state")
    return len(seen)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--integrated", action="store_true", help="Require synchronized gate and gait metadata")
    args = parser.parse_args()
    try:
        count = verify(args.directory, args.revision, args.integrated)
    except (ValueError, OSError, KeyError, TypeError) as error:
        parser.exit(1, f"OPENING_EVIDENCE FAIL: {error}\n")
    print(f"OPENING_EVIDENCE PASS: {count} distinct revision-matched frames; visual review still required")

if __name__ == "__main__":
    main()
