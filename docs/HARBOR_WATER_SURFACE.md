# Harbor water and North Slip

The [native review](art/north-slip/README.md) covers the Windows campaign and the Cascadia crossing. [North Slip](NORTH_SLIP.md) has the player route. This work retains both joined campaign planes, North Quay's physical perimeter, the original rental meshes, fixed-step gameplay and v1 save data.

## One surface

`SlipBasin` advances in physics time before the player. It supplies three directional bands, local phase, group modulation, wind gain and a moving transom. The third harmonic biases the face. Cross-sea chop perturbs the grade. A local phase derivative gives the direction and speed used at takeoff. In the surveyed launch strip an opposing, asymmetric short wave steepens in the shallows and dies on the dry apron. The ramp's mean depth is −0.72 + 0.236 × (x − 46.75) m, reaching 4 m at x = 66.75. The rest of the play basin keeps its existing soundings. The two piers and outer boom attenuate the central field with the existing exposure mask. This is a local approximation. There is no ray-traced diffraction, breaking-wave fluid solver or new deep-water collision.

The analytic height field permits a direct query at a hull station without inverting horizontal Gerstner displacement. A real-time spectral grid would add transforms, a synchronization boundary and extra work for a small, sheltered basin. Instead Blender bakes finer directional slopes offline with an FFT. These perturb lighting only. [Slip field](../shaders/slip_field.gdshaderinc) evaluates the gameplay bands at the same clock on both water and wake vertices. The original 256 by 288 grid retains its far edges. The final 16 rows now cover the last 8 m of harbor instead of collapsing at the seam. Central spacing is about 55 by 53 cm. CPU stations sample continuously between rendered triangles. Small interpolation errors remain, particularly in fast wash.

The exposed white shoulder is modulated by group energy and a filtered entrained-air mask. Foam loses coverage behind the crest. The 24 reused wash patches sample the displaced grid near their vertices. One short-lived, 112-droplet GPU emitter serves entries and powered wash. The moving transom adds a bounded, 26 m divergent train with a nominal 19.47° Kelvin half-angle. Only one rental can be occupied. The train can rock nearby unattended craft but follows the instantaneous heading. It does not preserve a history of all turns.

## Light and depth

Dielectric GGX, zero metallic and approximately 2% normal-incidence reflectance preserve sky, local light and renderer reflection contributions. Five dock apertures supply actual locations and colour for the bounded offscreen highlight approximation. The existing Forward+ quality profiles control screen reflections, from off to 24, 48 or 64 steps. No always-updating cubemaps were added. The opaque material retains SSR. A refracted ray intersects the inclined launch plane and samples the photographic substrate with RGB Beer–Lambert attenuation. This avoids a scene-colour copy across both harbor planes. It does not refract arbitrary moving objects. The Cascadia shader uses the smoothed coastal mask from relief.bin with its own −1.15 m datum. It never grants swimming permission. Higher-altitude wind rows and distance-filtered slope detail reduce aliasing.

Underwater, the eye must lie between the surveyed bed and local surface. Only then does the depth pass fade in across 17 cm. Reverse-Z distance, sunlight, weather, the surface underside, moving silt and a short caustic approximation control visibility. Exterior audio uses the same immersion fraction through WorldAudio's existing filter. No diving control or additional underwater map was introduced.

## Mechanics

Loaded mass estimates in kg are 88, 382, 1280 and 5420 in fleet order. They are tuning inputs. Effective waterplane area, mass, draft, speed and hull span set the damped heave and planing response. Four inboard stations and a centre sample determine vertical position, pitch and roll. The collision body stays upright to preserve swept motion and draft clearance. The rider's visual frame follows the hull. Lateral inertia decays by keel response. The board retains paddle momentum at pop-up and integrates grade, finite crest pressure, carving drag and braking. Losing the shoulder or stalling releases the rider. The original skate leg solver and courier skeleton remain in use. The ladder animation follows a validated instant collider landing and ends early if the rider moves away.

## Sources and audio

* [Blender authoring](../tools/art/forge_slip.py) produces [the kit and slope map](../assets/models/nightgrid/north_slip/tidal.json) with original dry-dock geometry, UVs, PBR finishes, a separate lower-detail mooring mesh, and importer LODs. Run Blender 5.3 in background with factory startup and this Python file. The original [rental hulls](../tools/art/author_north_slip.py) retain their identities. The moored service pontoon outside the western pier follows the sheltered surface vertically. It has no boarding interaction.
* [Central Exchange CC0 photographic concrete](../assets/models/nightgrid/central_exchange_curb/SOURCE.json) supplies colour, tangent normal and packed surface maps. The lining shader adds salt, dampness, iron streaks and biological staining around mean water. [Cascadia sources](../assets/models/cascadia/SOURCE.json) cover the CC0 rocky trail maps on the basin slab and coastal rock scan beyond the boom. The exterior rock arms are scenery. Public access, the marked channel and road coordinates are unchanged.
* The original 512² linear RGB data texture contains two signed directional slope components and an independent breakup channel. Mipmaps are enabled. It uses about 1.33 MiB if expanded to RGBA8 with the full mip chain. The measured viewport figure in the review is whole-renderer memory.

| Event | Existing assets and context | Route and lifetime |
| --- | --- | --- |
| slip.quay.lap / slip.face.break | [Harbor Ambience 1](../assets/audio/morrow_bay/SOURCE.md) by clif_creates, CC0. Nearest real wall or active shoulder. Depth of modulation follows wave amplitude, exposure and wind. | One spatial OutsideBeds loop, 32 m radius, stops outside range. |
| slip.motor.load | Existing Cinder load loop at the stern, inherited temporary engine timbre. Hull class and speed set pitch and gain. | One OutsideSFX loop, 27 m, active helm only. |
| slip.wash / slip.stroke / slip.entry | Existing tire spray recording reused for moving water. Stroke phase, speed and wind drive level. An entry uses a 280 ms transient before wash resumes. | One shared OutsideSFX voice. Entry has priority over strokes. Stops at rest or exit. |
| slip.submerge | Camera submergence eases the existing exterior cutoff toward 690 Hz. | No new bus. Clears at the surface and on teardown. |

The old per-launch noise generator has been removed. Vehicle samples are temporary reuse, not dedicated marine recordings. No new speech, inference, model downloads, music, or release listening approvals. Board, rescue and interaction prompts remain available with effects muted. New recordings should follow [Anubis studio](AUDIO_PRODUCTION_STUDIO.md).
