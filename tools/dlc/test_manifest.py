import hashlib
import json
import unittest

from manifest import manifest, resolve_available, validate_catalog

A = "nightgrid.fixture.side_job"
B = "nightgrid.fixture.shared"


def encode(value):
    return json.dumps(value, sort_keys=True).encode("utf-8")


def pack(key=A, deps=(), **overrides):
    value = {"schema": 1, "pack_id": key, "pack_version": "1.0.0",
             "content_api_min": 1, "content_api_max": 2, "dependencies": list(deps),
             "resource_prefix": "res://dlc/" + key + "/",
             "registrations": {"missions": [key + ":mission.first_shift"]}}
    value.update(overrides)
    return value


def catalog(*values):
    entries = []
    data = {}
    for value in values:
        key = value["pack_id"]
        raw = encode(value)
        data[key] = raw
        entries.append({"pack_id": key, "manifest_sha256": hashlib.sha256(raw).hexdigest(),
                        "pack_sha256": "a" * 64})
    return encode({"schema": 1, "packs": entries}), data


class CatalogTest(unittest.TestCase):
    def test_base_only(self):
        p, order = validate_catalog(*catalog())
        self.assertEqual(resolve_available(p, order, 1, {}), ((), {}))

    def test_dependency_order_and_availability(self):
        p, order = validate_catalog(*catalog(pack(A, [B]), pack(B)))
        self.assertEqual(order, (B, A))
        yes = dict(owned=True, installed=True, digest_verified=True)
        self.assertEqual(resolve_available(p, order, 1, {A: yes, B: yes}), ((B, A), {}))
        self.assertEqual(resolve_available(p, order, 1, {A: yes}),
                         ((), {B: "ownership-unavailable", A: "dependency-unavailable"}))
        for key, reason in (("owned", "not-owned"), ("installed", "not-installed"),
                            ("digest_verified", "digest-mismatch")):
            self.assertEqual(resolve_available(p, order, 1, {B: dict(yes, **{key: False}), A: yes})[1][B],
                             reason)
        self.assertEqual(resolve_available(p, order, 3, {A: yes, B: yes})[1][A], "incompatible-api")
        with self.assertRaises(ValueError):
            resolve_available(p, order, 1, {A: dict(yes, owned=1)})

    def test_reject_graph_errors(self):
        for values in [(pack(A, [B]),), (pack(A, [B]), pack(B, [A])),
                       (pack(), pack()), (pack(A, [B, B]), pack(B))]:
            with self.subTest(values=values), self.assertRaises(ValueError):
                validate_catalog(*catalog(*values))

    def test_manifest_strictness(self):
        for overrides in [
            {"schema": True}, {"pack_version": "01.0.0"}, {"content_api_min": True},
            {"content_api_min": 3}, {"resource_prefix": "res://dlc/../"},
            {"dependencies": [A]}, {"registrations": {"missions": [B + ":mission.x"]}},
            {"registrations": {"missions": [A + ":mission.x"] * 2}},
            {"registrations": {"scripts": []}}, {"extra": "unexpected"},
        ]:
            with self.subTest(overrides=overrides), self.assertRaises(ValueError):
                manifest(encode(pack(**overrides)))
        for data in [b'{"schema":1,"schema":1}', b'{"schema":NaN}', b' ' * (256*1024+1)]:
            with self.assertRaises(ValueError):
                manifest(data)

    def test_digest_and_identity(self):
        raw, data = catalog(pack())
        data[A] += b" "
        with self.assertRaisesRegex(ValueError, "digest mismatch"):
            validate_catalog(raw, data)
        raw, data = catalog(pack())
        data[B] = encode(pack(B))
        with self.assertRaisesRegex(ValueError, "unexpected manifest"):
            validate_catalog(raw, data)
        raw, data = catalog(pack())
        entry = json.loads(raw)
        data[A] = encode(pack(B))
        entry["packs"][0]["manifest_sha256"] = hashlib.sha256(data[A]).hexdigest()
        with self.assertRaisesRegex(ValueError, "identity mismatch"):
            validate_catalog(encode(entry), data)

    def test_order_independent_of_input(self):
        self.assertEqual(validate_catalog(*catalog(pack(B), pack(A)))[1],
                         validate_catalog(*catalog(pack(A), pack(B)))[1])


if __name__ == "__main__":
    unittest.main()
