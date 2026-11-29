"""Offline DLC catalog contract. No filesystem discovery, mounting or license grants."""
import hashlib
import json
import re

MAX_BYTES = 256 * 1024
MAX_PACKS = 64
MAX_DEPENDENCIES = 16
MAX_REGISTRATIONS = 256
PACK_ID = re.compile(r"nightgrid\.[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+")
LOCAL_ID = re.compile(r"[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+")
VERSION = re.compile(r"(?:0|[1-9][0-9]{0,5})\.(?:0|[1-9][0-9]{0,5})\.(?:0|[1-9][0-9]{0,5})")
DIGEST = re.compile(r"[0-9a-f]{64}")
KINDS = frozenset(("missions", "rewards", "regions", "venues", "items",
                   "vehicles", "properties", "music", "careers"))


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON key: " + key)
        result[key] = value
    return result


def reject_constant(value):
    raise ValueError("nonfinite JSON constant: " + value)


def decode(raw):
    require(isinstance(raw, bytes) and 0 < len(raw) <= MAX_BYTES, "invalid JSON byte size")
    try:
        return json.loads(raw.decode("utf-8"), object_pairs_hook=unique_object,
                          parse_constant=reject_constant)
    except (UnicodeError, RecursionError) as exc:
        raise ValueError("invalid JSON encoding or nesting") from exc


def matches(regex, value):
    return isinstance(value, str) and len(value) <= 96 and regex.fullmatch(value) is not None


def fields(value, expected):
    require(isinstance(value, dict) and set(value) == set(expected), "invalid object fields")


def integer(value, low, high):
    return type(value) is int and low <= value <= high


def schema(value):
    require(type(value) is int and value == 1, "unsupported schema")


def manifest(raw):
    m = decode(raw)
    fields(m, ("schema", "pack_id", "pack_version", "content_api_min", "content_api_max",
               "dependencies", "resource_prefix", "registrations"))
    schema(m["schema"])
    key = m["pack_id"]
    require(matches(PACK_ID, key), "invalid pack ID")
    require(matches(VERSION, m["pack_version"]), "invalid pack version")
    low, high = m["content_api_min"], m["content_api_max"]
    require(integer(low, 1, 65535) and integer(high, low, 65535), "invalid API range")
    require(m["resource_prefix"] == "res://dlc/" + key + "/", "invalid resource prefix")
    deps = m["dependencies"]
    require(isinstance(deps, list) and len(deps) <= MAX_DEPENDENCIES, "invalid dependencies")
    require(all(matches(PACK_ID, d) and d != key for d in deps), "invalid dependency ID")
    require(len(set(deps)) == len(deps), "duplicate dependency")
    registrations = m["registrations"]
    require(isinstance(registrations, dict) and set(registrations) <= KINDS, "invalid registration kind")
    seen = set()
    for kind, ids in registrations.items():
        require(isinstance(ids, list) and len(ids) <= MAX_REGISTRATIONS, "invalid registration count")
        for item in ids:
            require(isinstance(item, str) and item.startswith(key + ":") and
                    matches(LOCAL_ID, item[len(key)+1:]), "invalid registration namespace")
            require(item not in seen, "duplicate registration ID")
            seen.add(item)
            require(len(seen) <= MAX_REGISTRATIONS, "too many registrations")
    return m


def validate_catalog(raw, manifest_bytes):
    """Trusted base catalog bytes + exact pack-ID keyed manifest bytes -> validated order.

    Digest verifies manifest bytes, not PCK inventory or ownership. Caller supplies
    trust root; never discover arbitrary manifests or treat a digest as a license.
    """
    catalog = decode(raw)
    fields(catalog, ("schema", "packs"))
    schema(catalog["schema"])
    entries = catalog["packs"]
    require(isinstance(entries, list) and len(entries) <= MAX_PACKS, "invalid pack count")
    require(isinstance(manifest_bytes, dict), "invalid manifest input")
    packs = {}
    for e in entries:
        fields(e, ("pack_id", "manifest_sha256", "pack_sha256"))
        key = e["pack_id"]
        require(matches(PACK_ID, key) and key not in packs, "invalid or duplicate catalog ID")
        require(matches(DIGEST, e["manifest_sha256"]) and matches(DIGEST, e["pack_sha256"]),
                "invalid catalog digest")
        data = manifest_bytes.get(key)
        require(isinstance(data, bytes) and 0 < len(data) <= MAX_BYTES, "missing or oversized manifest")
        require(hashlib.sha256(data).hexdigest() == e["manifest_sha256"], "manifest digest mismatch")
        m = manifest(data)
        require(m["pack_id"] == key, "manifest identity mismatch")
        packs[key] = {"manifest": m, "pack_sha256": e["pack_sha256"]}
    require(set(manifest_bytes) == set(packs), "unexpected manifest input")
    visiting, visited, order = set(), set(), []

    def visit(key):
        require(key in packs, "unknown dependency: " + key)
        require(key not in visiting, "dependency cycle: " + key)
        if key in visited:
            return
        visiting.add(key)
        for dep in sorted(packs[key]["manifest"]["dependencies"]):
            visit(dep)
        visiting.remove(key)
        visited.add(key)
        order.append(key)

    for key in sorted(packs):
        visit(key)
    return packs, tuple(order)


def resolve_available(packs, order, api, observations):
    """Pure pre-mount plan. Explicit true required for each separate observation.

    Unknown is None. Missing observations never imply entitlement. No runtime
    license checks, PCK reads or mounts occur here.
    """
    require(integer(api, 1, 65535), "invalid current API")
    require(isinstance(observations, dict) and set(observations) <= set(packs),
            "unknown availability observation")
    for key, obs in observations.items():
        fields(obs, ("owned", "installed", "digest_verified"))
        require(all(v is None or type(v) is bool for v in obs.values()), "invalid availability state")
    ready, reasons = [], {}
    for key in order:
        m = packs[key]["manifest"]
        obs = observations.get(key, {})
        if not m["content_api_min"] <= api <= m["content_api_max"]:
            reason = "incompatible-api"
        elif obs.get("owned") is not True:
            reason = "ownership-unavailable" if obs.get("owned") is None else "not-owned"
        elif obs.get("installed") is not True:
            reason = "installation-unavailable" if obs.get("installed") is None else "not-installed"
        elif obs.get("digest_verified") is not True:
            reason = "integrity-unavailable" if obs.get("digest_verified") is None else "digest-mismatch"
        elif any(dep not in ready for dep in m["dependencies"]):
            reason = "dependency-unavailable"
        else:
            ready.append(key)
            continue
        reasons[key] = reason
    return tuple(ready), reasons
