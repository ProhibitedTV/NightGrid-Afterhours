"""Read-only texture source/import census. Estimates are not measured VRAM."""
import argparse
import json
from pathlib import Path, PurePosixPath
import re
import struct
import subprocess

EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp", ".exr", ".hdr", ".ktx2", ".tga", ".dds", ".svg"}
MAX_DIMENSION = 32768
MAX_JPEG_SCAN = 4 * 1024 * 1024


def dimensions(path):
    """Bounded PNG/JPEG header inspection; other formats explicitly unknown."""
    with path.open("rb") as f:
        head = f.read(24)
        if path.suffix.lower() == ".png":
            if len(head) != 24 or head[:8] != b"\x89PNG\r\n\x1a\n" or head[8:16] != b"\x00\x00\x00\rIHDR":
                return None
            w, h = struct.unpack(">II", head[16:24])
        elif path.suffix.lower() in {".jpg", ".jpeg"}:
            if head[:2] != b"\xff\xd8":
                return None
            f.seek(2)
            while f.tell() < MAX_JPEG_SCAN:
                if f.read(1) != b"\xff":
                    return None
                marker = f.read(1)
                while marker == b"\xff" and f.tell() < MAX_JPEG_SCAN:
                    marker = f.read(1)
                if not marker or marker in (b"\x00", b"\xd9", b"\xda"):
                    return None
                n = f.read(2)
                if len(n) != 2:
                    return None
                size = int.from_bytes(n, "big")
                if size < 2 or f.tell() + size - 2 > MAX_JPEG_SCAN:
                    return None
                if marker[0] in {0xc0,0xc1,0xc2,0xc3,0xc5,0xc6,0xc7,0xc9,0xca,0xcb,0xcd,0xce,0xcf}:
                    data = f.read(5)
                    if size < 7 or len(data) != 5:
                        return None
                    h, w = struct.unpack(">HH", data[1:])
                    break
                f.seek(size-2, 1)
            else:
                return None
        else:
            return None
    return (w, h) if 0 < w <= MAX_DIMENSION and 0 < h <= MAX_DIMENSION else None


def mip_bytes(width, height, mipmaps, block=False):
    """Hypothetical RGBA8 or 16-byte 4x4 BC5/BC7 storage, excluding overhead."""
    total = 0
    while True:
        total += ((width+3)//4)*((height+3)//4)*16 if block else width*height*4
        if not mipmaps or (width == 1 and height == 1):
            return total
        width, height = max(1,width//2), max(1,height//2)


def read_settings(path):
    # Godot .import uses Variant syntax. Only read exact, scalar keys in
    # [params]; never interpret arbitrary Variant expressions as Python.
    if not path.is_file() or path.is_symlink():
        return {}
    values = {}
    section = ""
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
        elif "=" in line and section in {"params", "remap"}:
            key, val = line.split("=", 1)
            values[(section,key.strip())] = val.strip()
    return values


def scalar(settings, key):
    value = settings.get(("params",key))
    if value in {"true","false"}:
        return value == "true"
    if value is not None and re.fullmatch(r"-?[0-9]{1,8}",value):
        return int(value)
    return None


def inspect(root, relative, tracked):
    src = root / relative
    side = relative + ".import"
    tracked_sidecar = side in tracked
    settings = read_settings(root / side)
    mode = scalar(settings, "compress/mode")
    normal = scalar(settings, "compress/normal_map")
    mips = scalar(settings, "mipmaps/generate")
    limit = scalar(settings, "mipmaps/limit")
    size_limit = scalar(settings, "process/size_limit")
    importer = settings.get(("remap","importer"))
    # Flags are review candidates, never inferred semantic proof. Paths are
    # hints only; actual use and renderer format must be checked separately.
    is_normal = normal == 1 or bool(re.search(r"(?:^|[_-])(?:nor_gl|normal|normalmap)(?:[_\-.]|$)",PurePosixPath(relative).name.lower()))
    is_3d_hint = relative.startswith(("assets/pbr/", "assets/models/"))
    flags = []
    if importer != '"texture"':
        flags.append("importer_unknown_or_nontexture")
    elif is_3d_hint:
        if mode in (0, 1):
            flags.append("review_gpu_compression")
        if mips is False:
            flags.append("review_mipmaps")
    if not settings:
        flags.append("import_settings_unavailable")
    elif not tracked_sidecar:
        flags.append("local_generated_settings")
    dims = dimensions(src)
    estimates = None
    if dims and mips is not None and limit in (-1, None) and size_limit in (0,None) and importer == '"texture"':
        estimates = {"rgba8_bytes_if_full_source_size": mip_bytes(*dims,mips),
                     "bc_16byte_blocks_if_full_source_size": mip_bytes(*dims,mips,block=True)}
    return {"path":relative,"source_bytes":src.stat().st_size,"dimensions":list(dims) if dims else None,
            "tracked_sidecar":tracked_sidecar,"settings_origin":"tracked" if tracked_sidecar and settings else "local" if settings else "unknown",
            "importer":importer,"compress_mode":mode,"normal_mode":normal,"mipmaps":mips,
            "mipmap_limit":limit,"size_limit":size_limit,"normal_hint":is_normal,"3d_path_hint":is_3d_hint,
            "flags":flags,"hypothetical_storage":estimates}


def census(root, paths):
    tracked = set(paths)
    rows = []
    missing = []
    for name in sorted(tracked):
        # Limit to game source roots; docs/test screenshots and tools are not
        # automatically runtime assets. Embedded GLTF data needs separate audit.
        p = PurePosixPath(name)
        if p.is_absolute() or ".." in p.parts or not name.startswith(("assets/","scenes/")) or p.suffix.lower() not in EXTENSIONS:
            continue
        src = root/name
        if not src.is_file() or src.is_symlink():
            missing.append(name)
            continue
        rows.append(inspect(root,name,tracked))
    return {"scope":"tracked assets/ and scenes/ image sources; no residency/usage inference",
            "source_count":len(rows),"tracked_sidecar_count":sum(r["tracked_sidecar"] for r in rows),
            "unknown_settings_count":sum(r["settings_origin"]=="unknown" for r in rows),
            "local_settings_count":sum(r["settings_origin"]=="local" for r in rows),
            "compression_review_count":sum("review_gpu_compression" in r["flags"] for r in rows),
            "mipmap_review_count":sum("review_mipmaps" in r["flags"] for r in rows),
            "missing_sources":missing,"rows":rows}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root",type=Path,default=Path(__file__).resolve().parent.parent)
    args = p.parse_args()
    root = args.root.resolve()
    tracked = subprocess.check_output(["git","-C",str(root),"ls-files","-z"]).decode("utf-8").split("\0")
    report = census(root,tracked)
    print(json.dumps(report,indent=2,sort_keys=True))


if __name__ == "__main__":
    main()
