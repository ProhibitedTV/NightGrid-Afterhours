"""Read-only repository inventory. Findings are candidates, never deletion instructions."""
import argparse
import collections
import hashlib
import json
import re
from pathlib import Path

def function_bodies(lines):
    """Conservative exact-text candidates, not a GDScript parser."""
    name = None
    body = []
    start = 0
    for number, line in enumerate(lines + ["# end"], 1):
        if line and not line[0].isspace():
            if name and body:
                yield name, start, "\n".join(body)
            match = re.match(r"(?:static )?func (\w+)\(", line)
            name = match.group(1) if match else None
            start = number
            body = []
        elif name and line.strip() and not line.lstrip().startswith("#"):
            body.append(line.rstrip())
    
# Deliberately lexical: same-file bare calls only, not dynamic dispatch.
# Strip ordinary quoted strings/comments before collecting call edges.
_TOKEN_NOISE = re.compile(r""" "(?:\\.|[^"\\])*" | '(?:\\.|[^'\\])*' | \#[^\n]* """, re.VERBOSE)
_LOCAL_CALL = re.compile(r"(?<![\w.])([A-Za-z_]\w*)\s*\(")
_HOT_PATTERNS = [
    (r"\b(?:load|ResourceLoader\.load)\s*\(", "resource load"),
    (r"\.new\s*\(", "allocation"),
    (r"\.instantiate\s*\(", "scene instantiation"),
    (r"\b(?:get_children|find_children|get_nodes_in_group)\s*\(", "tree traversal"),
    (r"\b(?:sort|sort_custom|duplicate)\s*\(", "collection work"),
    (r"\b(?:FileAccess|DirAccess)\.(?:open|open_encrypted|open_compressed)\s*\(", "file access"),
    (r"\b(?:get_node|get_node_or_null)\s*\(", "node lookup"),
    (r"\b(?:create_timer|create_tween)\s*\(", "timer or tween creation"),
]

def frame_helper_candidates(path, entries):
    bodies = {name: (line, _TOKEN_NOISE.sub(" ", body)) for name, line, body in entries}
    edges = {name: sorted(set(_LOCAL_CALL.findall(body)) & bodies.keys())
             for name, (_, body) in bodies.items()}
    findings = []
    for entry in ("_process", "_physics_process"):
        if entry not in bodies:
            continue
        visited = {entry}
        pending = collections.deque([(entry,)])
        while pending:
            chain = pending.popleft()
            for callee in edges[chain[-1]]:
                if callee in visited:
                    continue
                visited.add(callee)
                next_chain = (*chain, callee)
                pending.append(next_chain)
                line, body = bodies[callee]
                for pattern, category in _HOT_PATTERNS:
                    count = len(re.findall(pattern, body))
                    if count:
                        findings.append({"path": path, "entry": entry, "function": callee,
                                         "line": line, "call_chain": list(next_chain),
                                         "category": category, "matches": count})
    return findings

def inventory(root):
    sizes = collections.Counter()
    hashes = collections.defaultdict(list)
    scripts = []
    references = collections.defaultdict(set)
    assets = []
    functions = collections.defaultdict(list)
    hot_candidates = []
    helper_candidates = []
    lifecycle = []
    for path in sorted(root.rglob("*")):
        rel = path.relative_to(root)
        if any(p.startswith(".") or p in {"builds", "dist", "__pycache__"} for p in rel.parts):
            continue
        if not path.is_file() or path.is_symlink():
            continue
        if rel.parts[0] not in {"scripts", "scenes", "assets", "shaders", "tools", "tests"}:
            continue
        size = path.stat().st_size
        sizes[rel.parts[0]] += size
        if path.suffix in {".gd", ".tscn", ".tres", ".godot", ".gdshader", ".json", ".cfg"}:
            source = path.read_text(encoding="utf-8", errors="replace")
            for target in re.findall(r'res://[^"\'\s<>]+', source):
                references[target.removeprefix("res://")].add(rel.as_posix())
        if rel.parts[0] == "assets" and size:
            assets.append(rel.as_posix())
            digest = hashlib.sha256()
            with path.open("rb") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(chunk)
            hashes[(size, digest.hexdigest())].append(rel.as_posix())
        if path.suffix == ".gd":
            lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
            entries = list(function_bodies(lines))
            helper_candidates.extend(frame_helper_candidates(rel.as_posix(), entries))
            for name, line, body in entries:
                if name in {"_process", "_physics_process"}:
                    for pattern, category in [(r"\b(?:load|ResourceLoader\.load)\s*\(", "resource load"), (r"\.new\s*\(", "allocation"), (r"\.instantiate\s*\(", "scene instantiation"), (r"\b(?:get_children|find_children|get_nodes_in_group)\s*\(", "tree traversal"), (r"\b(?:sort|sort_custom|duplicate)\s*\(", "collection work")]:
                        count = len(re.findall(pattern, body))
                        if count:
                            hot_candidates.append({"path": rel.as_posix(), "function": name, "line": line, "category": category, "matches": count})
                if len(body.splitlines()) >= 5:
                    functions[body].append({"path": rel.as_posix(), "function": name, "line": line})
            markers = {}
            for category, pattern in {
                "signal_connect": r"\.connect\s*\(",
                "signal_disconnect": r"\.disconnect\s*\(",
                "timer_creation": r"\bcreate_timer\s*\(",
                "tween_creation": r"\bcreate_tween\s*\(",
                "tween_kill": r"\.kill\s*\(",
                "node_attach": r"\badd_child\s*\(",
                "node_release": r"\b(?:queue_free|free|remove_child)\s*\(",
                "exit_hook": r"^func _exit_tree\s*\(",
            }.items():
                hits = [i for i, line in enumerate(lines, 1) if re.search(pattern, line)]
                if hits:
                    markers[category] = hits
            if markers:
                lifecycle.append({"path": rel.as_posix(), "markers": markers})
            scripts.append({"path": rel.as_posix(), "lines": len(lines),
                "frame_callbacks": [line.strip() for line in lines if line.lstrip().startswith(("func _process(", "func _physics_process("))]})
    return {"bytes_by_tree": dict(sizes), "scripts": sorted(scripts, key=lambda s: (-s["lines"], s["path"])),
            "identical_asset_candidates": [{"bytes_each": k[0], "sha256": k[1], "paths": v} for k,v in sorted(hashes.items()) if len(v)>1],
            "lifecycle_review_candidates": lifecycle,
            "frame_callback_cost_candidates": hot_candidates,
            "frame_helper_cost_candidates": helper_candidates,
            "frame_helper_limitations": "Lexical same-file bare calls only; shortest discovered path per callback/helper; recursion bounded. May miss multiline syntax, self/member calls, inherited methods, signal callbacks and dynamic dispatch. Conditional calls are not frequency or timing evidence.",
            "identical_function_body_candidates": [v for v in functions.values() if len({x["path"] for x in v}) > 1],
            "asset_reference_candidates": [{"path": a, "literal_referrers": sorted(references[a])} for a in assets],
            "limitations": "Literal references omit dynamic paths, UID references, imported dependencies and export rules. Disk inventory only; not runtime memory, reachability, or proof of safe deletion."}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    print(json.dumps(inventory(args.root.resolve()), indent=2))
