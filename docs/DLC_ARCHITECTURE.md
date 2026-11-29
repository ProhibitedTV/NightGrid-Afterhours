# DLC and optional Steam distribution architecture

Status: proposed design, tracked by #644. This document does not implement a loader, create Steam products, assign regions to paid DLC, or approve commercial release. The complete base game is the priority. Reuse the authored city and regional contracts in [CASCADIA_WORLD_ARCHITECTURE.md](CASCADIA_WORLD_ARCHITECTURE.md) and the clearance gate in [COMMERCIAL_RELEASE_CLEARANCE.md](COMMERCIAL_RELEASE_CLEARANCE.md).

## Why now

Main currently exports all resources in the Windows Desktop preset and uses a v1 GameSession save with a seeded world manifest. The pending canonical city transition (#561/#200) is the opportunity to establish durable content identity before public saves exist. Do not introduce a competing save rewrite or require Steam to develop, test or run the game outside Steam.

## Product boundaries

- Base: Morrow Bay, coherent campaign and its supported gameplay systems. Bug fixes, accessibility, performance, save reliability and necessary balance changes are base patches, not paywalls.
- Optional free or paid packs: additional narrative, careers, properties, clothing, vehicles, activities, interiors, music and potentially connected Cascadia destinations. Ironhaven and Silica Valley are examples from the existing provisional atlas, not promised DLC or decisions to charge for those cities.
- Soundtrack may be a separate Steam soundtrack product; in-game music usage still requires its own rights and asset clearance.
- Not planned: mandatory online login, recurring monetization, arbitrary script mods, pay-to-progress mechanics or making the base campaign depend on a purchase.

## Content contract (proposed v1)

A base-shipped trusted catalog maps each stable internal pack ID to a manifest digest, supported content API range, expected pack digest and platform distribution identifiers. Internal pack IDs never depend on Steam AppIDs or file ordering. All releases pin the Godot/export toolchain and base revision. Example manifest (illustrative local free fixture, not a real product):

```json
{
  "schema": 1,
  "pack_id": "nightgrid.fixture.side_job",
  "pack_version": "1.0.0",
  "content_api_min": 1,
  "content_api_max": 1,
  "dependencies": [],
  "resource_prefix": "res://dlc/nightgrid.fixture.side_job/",
  "registrations": {
    "missions": ["nightgrid.fixture.side_job:mission.first_shift"],
    "rewards": ["nightgrid.fixture.side_job:item.keepsake"]
  }
}
```

Manifest sizes, entry counts and dependency depth are bounded; validate types, normalized IDs, path containment, unique identities, compatible versions, known dependencies and cycles. Catalog and manifests are read before resource activation. The pack digest belongs in the trusted catalog or authenticated external metadata, never self-certified by the pack. Actual resource inventories must be checked at build time against the allowed namespace and resource types, including imported-resource dependencies, not merely the declared manifest. Only trusted first-party builds ship. Base code owns gameplay logic; packs supply authored scenes/resources and declarative registrations against documented hooks. No arbitrary code/plugin discovery or user-folder pack scanning. Hash verification is integrity, not proof of entitlement or anti-tamper security.

## Distribution and boot

Platform provider returns independently observed entitlement and install state, including unknown/unavailable. Core remains usable when platform initialization fails. A standalone provider supports explicitly distributed free content; debug fixture grants cannot be enabled in a commercial export. A future Steam provider queries the SDK for ownership/installation and handles changes at safe boundaries; never infer ownership from a filename. Do not invent offline entitlement caching or force online checks each frame. Validate actual Steam offline behavior before shipping.

Boot sequence: load base trusted catalog -> obtain entitlement/install snapshot -> validate manifests/dependencies/expected hashes -> mount eligible packs in deterministic order -> register data -> validate graph and references -> expose content to menu, session and regional coordinator. Use Godot ProjectSettings.load_resource_pack(path, false) before dependent resource preloads; choose an early bootstrap boundary and test actual exported builds. No overriding base paths; collision checks remain necessary even with replace_files=false. Mount failure cannot expose partially registered content. A failed optional pack is unavailable, with diagnostics; if a restart is needed to clear partially mounted resources, require it. Prefer restart for installs/removals; no live unmount assumption. A base-only executable must not preload optional resources at parse time.

Keep base and DLC export inputs separately enumerated; replace or constrain all_resources before distribution. Export the optional PCK independently, inspect the emitted resource/dependency inventory, and ensure base export contains no optional binary art or secrets. Shared base resources should not be duplicated in each depot. Pin compatible versions and test base patch + older compatible pack, incompatible pack, rollback and dependency failure.

## Saves and missing content

Extend the pending authored save contract, not the existing prototype format in parallel. Keep save schema, world layout revision, content API and pack versions distinct. Persist stable content IDs, per-pack state and required active content IDs (not every installed pack); never persist platform licenses as authority. Preserve unknown optional state losslessly within the save budget. A player buying DLC can load a base save and discover new missions via existing systems.

Before scene restore, classify missing required location/mission/vehicle/item references. If active content is absent, offer reinstall/enable, return from a verified safe base anchor using an explicitly confirmed recovery copy, or cancel. Preserve original slot, all pack progression and opaque records. Do not silently reset progress, delete DLC possessions, teleport into invalid geometry or overwrite a cloud copy. For optional unavailable inventory/properties/quests keep records dormant, surface understandable placeholders and prevent use until resolved. Do not duplicate reward claims on reinstall. Test reinstallation, removal, partial ownership, incompatible updates, two devices, corrupt saves and rollback. Public save compatibility is a release obligation; historical prototype migration waiver remains in place. Steam Cloud should sync only account-scoped stable save data, with tested conflict handling, not PCKs, telemetry or caches.

## World and performance integration

Pack registration is a one-time operation, with immutable catalogs and invalidation at restart/explicit safe transitions. Reuse regional atlas stable IDs, local coordinate systems, road graph and travel state machine. Locked/unavailable destination remains a safe, physically bounded route; use base-owned corridor and return anchors. Activate destination only after collision, mission, navigation and resource readiness. No global preload of all regions, no duplicate city simulations, no per-frame license checks, no separate DLC gameplay engine. Maintain existing frame and memory budgets and resource ownership. First fixture is a small side job/reward and optional destination stub; no art generation or commercial DLC work required.

## Implementation gates

1. Before canonical public save freeze: agree identifiers, content API and missing-pack save behavior with #561/#200 and #592/#593.
2. Pure validator + provider: dependency ordering, malformed/duplicate/cyclic IDs, unknown versions, entitlement unavailable, base-only tests.
3. Real exported local PCK fixture: no base asset leakage, incompatible/corrupt packs rejected before mount, stable registration and no base resource replacement. Windows exported smoke without Steam and with fixture.
4. Mission/reward and regional hooks: save/reload, uninstall/reinstall, no duplicate rewards, safe arrival/return and unavailable route. Native RTX 3060 12GB 1080p Forward+ matched base-only A/B with p50/p95/p99/max, RAM/VRAM, startup, draw counts, active resources and install size. Target 60 FPS; measure rather than claim.
5. Steam integration only when actual release is approved: evaluate maintained compatible Steamworks Godot binding and redistribution license, set actual base/DLC AppIDs and depots/packages in Steamworks, upload to restricted beta via SteamPipe, validate BIsDlcInstalled plus ownership/install separation, offline behavior, client install/uninstall, Cloud conflict tests, UI and rights review. No placeholder production IDs, account secrets or build credentials in Git.
6. Each expansion: source-locked export inventory, commercial clearance #547, licenses/notices, generated asset provenance and relevant store disclosures; distinct native test/release evidence. Base game and DLC patches retain compatible saves.

## References

- Godot: https://docs.godotengine.org/en/stable/tutorials/export/exporting_pcks.html
- Steamworks DLC: https://partner.steamgames.com/doc/store/application/dlc
- Steamworks ISteamApps: https://partner.steamgames.com/doc/api/ISteamApps
- Steam Cloud: https://partner.steamgames.com/doc/features/cloud

No Steam SDK selection or AppID has been approved. No release dates, pricing or paid geography assigned. No production runtime integration is enabled by this design. The isolated engine probe below is test infrastructure, not a production loader.

## Godot engine research and integration constraints (Nov 28, 2026)

- Godot 4.7 documentation: [PCK export and load](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_pcks.html), [ProjectSettings](https://docs.godotengine.org/en/4.7/classes/class_projectsettings.html#class-projectsettings-method-load-resource-pack), [PCKPacker](https://docs.godotengine.org/en/4.7/classes/class_pckpacker.html), [threaded resources](https://docs.godotengine.org/en/4.7/tutorials/io/background_loading.html), [thread safety](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html), [ResourceUID](https://docs.godotengine.org/en/4.7/classes/class_resourceuid.html).
- Candidate startup design: a base-owned ContentBootstrap autoload before GameSession, with pack activation in _init and no dependencies on optional preloaded scenes. This is a future integration spike, not a project.godot change. Use explicit catalog paths (DirAccess is not a reliable enumeration of newly mounted res:// files). Use FileAccess for JSON; ResourceLoader for Godot resources. ResourceUIDs help editor references survive renames but are not stable gameplay IDs; audit duplicate UIDs, remaps, import artifacts and path collisions in each real export.
- DLC uses full independent packs, not delta patch chains. Godot also supports patch PCKs, but delta patches require exact preceding binaries/order. Archive release binaries and let SteamPipe manage distribution updates; base patches remain base-owned.
- Load only known trusted packs; false replacement is a defense against overwriting existing paths, not a sandbox or authorization mechanism. Never mount a candidate just to inspect it. Export inventory and digest checks precede loading. Test in packaged game, since loose editor resources can behave differently.
- Queue threaded resource loading only for the next eligible travel leg. Poll status from the travel coordinator at its bounded cadence; call load_threaded_get only after THREAD_LOAD_LOADED, handle failures, instantiate/attach active nodes on the main thread, and retain the existing collision readiness gate. Loading resources is distinct from shader compilation and scene activation; measure each.
- Steam ownership and file availability are separate. Use distinct observations from Steam's subscription/install APIs and verify local pack bytes. The official DLC guidance supports separate depots associated with the base application; native standalone must not depend on the SDK. Test installed/uninstalled, ownership revocation, offline and client unavailable in a restricted beta before shipping.

### Engine probe (isolated)

`python tools/dlc/probe_pck.py --godot godot` creates a temporary miniature project and synthetic PCKs via PCKPacker, then verifies base-only absence, hash rejection before mount, no replacement of a base-pack sentinel, and explicit loading/instantiation of an optional scene. Runs on the pinned 4.7.2 editor binary; no game project, player save, GPU asset production or Steam changes. The dedicated CI job must pass before claiming this proof. It is deliberately NOT a real DLC export, a security boundary, a manifest validator, Steam ownership test, or native performance benchmark. Follow with independent real export presets/import dependency and exported Windows acceptance, per gate 3.

### Offline manifest contract prototype

`tools/dlc/manifest.py` implements a strict Python build-time reference validator for the v1 schema, bounded catalog size, namespaced registrations, exact manifest digests, unique IDs, dependency order and explicit ownership/install/integrity observations. Run `python -m unittest discover -s tools/dlc -p 'test_*.py' -v`. Availability output is a proposed pre-mount plan only. The caller must supply a trusted catalog and independently verified observations; no Steam claims, PCK inventory checks, runtime grants or GDScript parity are implemented. Full runtime adoption remains gated on exported fixture and save coordination. The synthetic probe script is stored as a template and copied into the isolated project so project-wide resource scanning cannot mistake synthetic paths for game dependencies.
