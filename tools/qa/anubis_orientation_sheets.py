"""Build labeled orthogonal contact sheets from actual Godot framebuffer PNGs."""
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path("qa-output/anubis-orientation")
rows = json.loads((root / "geometry.json").read_text())
views = ["plus-x", "minus-x", "plus-y", "minus-y", "plus-z", "minus-z", "iso"]
contract = json.loads(Path("docs/qa/anubis_orientation_contract.json").read_text())
expected_ids = [row["id"] for row in contract["assets"]]
expected_runtime = {row["path"] for row in contract["assets"] if row["path"].startswith("assets/art/anubis/")}
actual_runtime = {p.as_posix() for p in Path("assets/art/anubis").rglob("*.glb")}
assert expected_runtime == actual_runtime, f"Runtime orientation coverage mismatch: missing={actual_runtime-expected_runtime}, stale={expected_runtime-actual_runtime}"
assert len(expected_ids) == len(set(expected_ids))
assert [row["id"] for row in rows] == expected_ids, "Missing, duplicate, or out-of-order captures"
for row in rows:
    if "expected_sha256" in row:
        assert row["source_sha256"] == row["expected_sha256"], row["id"]
manifest = {}
for row in rows:
    stem = row["id"].replace("/", "__")
    sheet = Image.new("RGB", (1280, 800), "#20262d")
    draw = ImageDraw.Draw(sheet)
    draw.text((16, 12), row["id"] + " - SOURCE ORIENTATION REVIEW", fill="white")
    draw.text((16, 30), "Target: " + row["required_up"] + " | " + row["required_front"], fill="#d0dbe4")
    for i, name in enumerate(views):
        path = root / f"{stem}__{name}.png"
        with Image.open(path) as im:
            assert im.width >= 480 and im.height >= 360
            im = im.convert("RGB")
            im.thumbnail((310, 335))
            x, y = (i % 4) * 320 + 5, (i // 4) * 370 + 58
            sheet.paste(im, (x, y + 19))
            draw.text((x, y), name + " camera (source axis)", fill="white")
        manifest[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    draw.text((965, 435), "REVIEW ONLY", fill="#ffc98a")
    draw.text((965, 455), "Up/front not assumed", fill="white")
    draw.text((965, 475), "AABB: " + str([round(x,3) for x in row["imported_aabb_size"]]), fill="white")
    if "identity_envelope_utilization_xyz" in row:
        draw.text((965, 495), "Fit: " + str([round(x,2) for x in row["identity_envelope_utilization_xyz"]]), fill="white")
    sheet.save(root / f"{stem}__contact.jpg", quality=91)
(root / "frame-hashes.json").write_text(json.dumps(manifest, indent=2) + "\n")
assert len(manifest) == 7 * len(expected_ids), len(manifest)
print("ORIENTATION CONTACT SHEETS PASS:", len(rows), len(manifest))
