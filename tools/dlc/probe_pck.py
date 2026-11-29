"""Isolated Godot PCK behavior probe. No game export or save access."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    version = subprocess.check_output([args.godot, "--version"], text=True, timeout=15).strip()
    if not version.startswith("4.7.2.stable."):
        raise SystemExit(f"Expected Godot 4.7.2 stable; got {version}")
    with tempfile.TemporaryDirectory(prefix="nightgrid-dlc-probe-") as tmp:
        root = Path(tmp)
        (root / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="NightGrid isolated DLC probe"\n'
            '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
        (root / "probe.gd").write_bytes(Path(__file__).with_name("probe.gd.in").read_bytes())
        env = dict(os.environ, XDG_DATA_HOME=str(root/"data"), XDG_CONFIG_HOME=str(root/"config"),
                   XDG_CACHE_HOME=str(root/"cache"))
        result = subprocess.run([args.godot, "--headless", "--path", str(root),
                                 "--script", "res://probe.gd"], cwd=root, env=env,
                                capture_output=True, text=True, timeout=60)
        output = result.stdout + result.stderr
        print(output, end="")
        if result.returncode or "DLC_PCK_PROBE PASS" not in output or "SCRIPT ERROR:" in output:
            raise SystemExit("Isolated Godot pack probe failed")


if __name__ == "__main__":
    main()
