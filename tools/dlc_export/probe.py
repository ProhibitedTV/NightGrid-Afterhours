"""Export and launch a miniature base game with an independent optional PCK.

Test-only, Linux headless. No NightGrid game resources, Steam or real saves.
"""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
import shutil
import subprocess
import tempfile

PACK = "nightgrid.fixture.side_job"
PREFIX = "dlc/" + PACK
ROOM = "res://" + PREFIX + "/room.tscn"
TEXTURE = "res://" + PREFIX + "/badge.svg"

BOOT = r'''
extends Node
const ROOM = "@ROOM@"
const TEXTURE = "@TEXTURE@"

func fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)

func _uid_available(uid: int) -> bool:
	return not ResourceUID.has_id(uid) or ResourceUID.get_id_path(uid) == TEXTURE

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		fail("Expected mode, trusted digest and fixture texture UID")
		return
	var mode := args[0]
	var pack := OS.get_executable_path().get_base_dir().path_join("optional.pck")
	if ResourceLoader.exists(ROOM) or ResourceLoader.exists(TEXTURE):
		fail("Optional resource leaked into base export")
		return
	var eligible := FileAccess.file_exists(pack) and FileAccess.get_sha256(pack) == args[1]
	var uid := ResourceUID.text_to_id(args[2])
	if uid == ResourceUID.INVALID_ID or ResourceUID.id_to_text(uid) != args[2]:
		fail("Invalid fixture UID")
		return
	if mode == "absent" or mode == "rejected":
		if eligible or ResourceLoader.exists(ROOM) or ResourceLoader.exists(TEXTURE):
			fail("Unexpected optional content")
			return
	elif mode == "uid-conflict":
		# Force a conflicting base identity for this isolated test only.
		if not eligible or ResourceUID.has_id(uid):
			fail("Cannot establish UID collision fixture")
			return
		ResourceUID.add_id(uid, "res://base.tscn")
		if _uid_available(uid) or ResourceLoader.exists(ROOM) or ResourceUID.get_id_path(uid) != "res://base.tscn":
			fail("Conflicting UID must prevent mount without changing base mapping")
			return
	elif mode == "installed" or mode == "installed-uid":
		if mode == "installed-uid" and not _uid_available(uid):
			fail("Expansion UID conflicts with base")
			return
		if not eligible or not ProjectSettings.load_resource_pack(pack, false):
			fail("Eligible PCK failed to mount")
			return
		if mode == "installed-uid":
			if not ResourceUID.has_id(uid):
				ResourceUID.add_id(uid, TEXTURE)
			if ResourceUID.get_id_path(uid) != TEXTURE or not ResourceLoader.exists(args[2]):
				fail("Explicit expansion UID registration failed")
				return
		var scene := ResourceLoader.load(ROOM, "PackedScene") as PackedScene
		if scene == null:
			fail("Optional exported scene missing")
			return
		var room := scene.instantiate()
		var badge := room.get_node_or_null("Badge") as Sprite2D
		if badge == null or badge.texture == null or badge.texture.get_size() != Vector2(16, 16):
			room.free()
			fail("Imported texture dependency missing")
			return
		add_child(room)
		room.free()
	else:
		fail("Unknown mode")
		return
	if str(ProjectSettings.get_setting("application/config/name")) != "NightGrid export fixture":
		fail("Base project identity changed")
		return
	print("DLC_EXPORTED_FIXTURE PASS: " + mode)
	get_tree().quit(0)
'''.replace("@ROOM@", ROOM).replace("@TEXTURE@", TEXTURE)


def preset(index, name, selected, target):
    return f'''[preset.{index}]
name="{name}"
platform="Linux"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="scenes"
export_files=PackedStringArray("{selected}")
include_filter=""
exclude_filter=""
export_path="{target}"
encryption_include_filters=""
encryption_exclude_filters=""
[preset.{index}.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
'''


def run(command, cwd, marker=None, reject_uid_warning=False):
    result = subprocess.run(command, cwd=cwd, capture_output=True, text=True, timeout=120)
    output = result.stdout + result.stderr
    print(output, end="")
    if (result.returncode or "SCRIPT ERROR:" in output or "Parse Error:" in output
            or (marker and marker not in output)
            or (reject_uid_warning and "invalid UID:" in output)):
        raise RuntimeError("Command failed: " + repr(command))


def audit_fixture(base_path, optional_path):
    # This optional diagnostic imports the separately authored inventory tool.
    # Do not use this fixture policy as a production release allowlist.
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dlc_inventory"))
    from inventory import compare, inventory, GENERATED_SHARED

    base, optional = inventory(base_path), inventory(optional_path)
    report = compare(base, optional, PACK)
    print(json.dumps(report, indent=2, sort_keys=True))
    expected = {PREFIX + "/badge.svg.import", PREFIX + "/room.tscn.remap"}
    outside = report["outside_namespace"]
    if (len(base) != 7 or len(optional) != 7
            or any(k.startswith(PREFIX + "/") for k in base)
            or set(report["namespaced"]) != expected
            or {x["path"] for x in report["collisions"]} != GENERATED_SHARED
            or not all(x["known_generated_metadata"] for x in report["collisions"])
            or len(outside) != 2
            or sum(k.startswith(".godot/imported/") and k.endswith(".ctex") for k in outside) != 1
            or sum(k.startswith(".godot/exported/") and k.endswith(".scn") for k in outside) != 1
            or report["release_approved"]):
        raise RuntimeError("Unexpected actual fixture inventory; review export contract")
    print("DLC_REAL_INVENTORY PASS: 7 base + 7 optional entries; 3 metadata collisions, 2 authored remaps, 2 compiled resources")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", default="godot")
    p.add_argument("--audit-inventory", action="store_true")
    p.add_argument("--register-uid", action="store_true")
    args = p.parse_args()
    godot = shutil.which(args.godot)
    if not godot:
        raise SystemExit("Godot executable not found")
    version = subprocess.check_output([godot, "--version"], text=True, timeout=15).strip()
    if not version.startswith("4.7.2.stable."):
        raise SystemExit("Expected Godot 4.7.2 stable: " + version)
    with tempfile.TemporaryDirectory(prefix="nightgrid-export-fixture-") as tmp:
        root = Path(tmp)
        src = root / "source"
        delivery = root / "delivery"
        src.mkdir()
        delivery.mkdir()
        (src / PREFIX).mkdir(parents=True)
        (src / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="NightGrid export fixture"\n'
            'run/main_scene="res://base.tscn"\n[rendering]\n'
            'renderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
        (src / "base.gd").write_text(BOOT, encoding="utf-8")
        (src / "base.tscn").write_text(
            '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://base.gd" id="1"]\n'
            '[node name="Base" type="Node"]\nscript = ExtResource("1")\n', encoding="utf-8")
        (src / PREFIX / "badge.svg").write_text(
            '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">'
            '<rect width="16" height="16" fill="#36ccaa"/></svg>', encoding="utf-8")
        (src / PREFIX / "room.tscn").write_text(
            f'[gd_scene load_steps=2 format=3]\n[ext_resource type="Texture2D" path="{TEXTURE}" id="1"]\n'
            '[node name="OptionalRoom" type="Node2D"]\n[node name="Badge" type="Sprite2D" parent="."]\n'
            'texture = ExtResource("1")\n', encoding="utf-8")
        (src / "export_presets.cfg").write_text(
            preset(0, "Base", "res://base.tscn", "../delivery/fixture.x86_64") + "\n" +
            preset(1, "Optional", ROOM, "../optional.pck"), encoding="utf-8")
        exe = delivery / "fixture.x86_64"
        optional = root / "optional.pck"
        run([godot, "--headless", "--path", str(src), "--import", "--quit"], src)
        # Godot generates this source-side import identity before export. The
        # fixture runner is the trusted producer; this is not a player grant.
        import_text = (src / PREFIX / "badge.svg.import").read_text(encoding="utf-8")
        uids = re.findall(r'^uid="(uid://[a-z0-9]+)", "Base", str(exe)], src)
        run([godot, "--headless", "--path", str(src), "--export-pack", "Optional", str(optional)], src)
        for path in (exe, delivery / "fixture.pck", optional):
            if not path.is_file() or not path.stat().st_size:
                raise RuntimeError("Missing export: " + str(path))
        if args.audit_inventory:
            audit_fixture(delivery / "fixture.pck", optional)
        digest = hashlib.sha256(optional.read_bytes()).hexdigest()
        # Ensure runtime cannot accidentally resolve the editor's loose project.
        shutil.rmtree(src)
        def launch(mode):
            run([str(exe), "--headless", "--", mode, digest, uid], delivery,
                "DLC_EXPORTED_FIXTURE PASS: " + mode,
                reject_uid_warning=(mode == "installed-uid"))
        launch("absent")
        installed = delivery / "optional.pck"
        shutil.copyfile(optional, installed)
        if args.register_uid:
            launch("uid-conflict")
            launch("installed-uid")
            print("DLC_EXPLICIT_UID PASS: conflict rejected before mount; registered texture resolves without fallback")
        else:
            launch("installed")
        with installed.open("ab") as file:
            file.write(b"tampered")
        launch("rejected")
        installed.unlink()
        launch("absent")
        print("DLC_EXPORT_ROUNDTRIP PASS: independently exported base and optional PCK, fresh-process install, tamper, removal")


if __name__ == "__main__":
    main()
, import_text, re.MULTILINE)
        if len(uids) != 1:
            raise RuntimeError("Expected one exact imported texture UID")
        uid = uids[0]
        run([godot, "--headless", "--path", str(src), "--export-release", "Base", str(exe)], src)
        run([godot, "--headless", "--path", str(src), "--export-pack", "Optional", str(optional)], src)
        for path in (exe, delivery / "fixture.pck", optional):
            if not path.is_file() or not path.stat().st_size:
                raise RuntimeError("Missing export: " + str(path))
        if args.audit_inventory:
            audit_fixture(delivery / "fixture.pck", optional)
        digest = hashlib.sha256(optional.read_bytes()).hexdigest()
        # Ensure runtime cannot accidentally resolve the editor's loose project.
        shutil.rmtree(src)
        def launch(mode):
            run([str(exe), "--headless", "--", mode, digest], delivery,
                "DLC_EXPORTED_FIXTURE PASS: " + mode)
        launch("absent")
        installed = delivery / "optional.pck"
        shutil.copyfile(optional, installed)
        launch("installed")
        with installed.open("ab") as file:
            file.write(b"tampered")
        launch("rejected")
        installed.unlink()
        launch("absent")
        print("DLC_EXPORT_ROUNDTRIP PASS: independently exported base and optional PCK, fresh-process install, tamper, removal")


if __name__ == "__main__":
    main()
