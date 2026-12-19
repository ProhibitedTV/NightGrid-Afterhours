# Photographic street network

Extends the real Central Exchange photo-asphalt pilot to the existing 9×9
road grid. Replaces the 18 overlapping visual road boxes with two
meshes sharing [one weather-responsive finish](CITYWIDE_SURFACE_WEATHER.md). Each
junction and road segment has world-anchored 3 m UVs and explicit tangent
normals. Tire and shoulder wear fade at crossings. Road surfaces use
[Rob Tuytel’s Asphalt 02](https://polyhaven.com/a/asphalt_02), with CC0
[original maps and checksums](../assets/pbr/asphalt_02/SOURCE.json).
The material blends two orientations of the same scan to break the repeated
repair seam. Both tangent normal samples transform into the common road frame.
Existing roofs retain their bitumen maps. No runtime
downloads, new lights, collision, save fields or per-frame geometry. The
existing road paint, signals, ground collider and layout are unchanged.
The separate hero road overlay was retired. No claim of native visual or FPS acceptance.

Review actual before/after images from the same camera and clock. The
automated gallery capture uses Godot 4.7.2 Compatibility; native Forward+
F10 screenshots and F8 frame traces at Morrow Bay's market and Central
Exchange still determine material/reflection acceptance. Watch for
repeating texture, overly dark asphalt, and visible transitions at the
hero overlay. The new scene test verifies exact original footprint,
non-overlap, UV/tangent geometry, shared maps and two-drawable budget.

## Capture evidence
The [seven-image capture run](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/44954026080) completed successfully using source 1645d87; the intervening 4f818a0 commit changes only test tolerances/type annotations. Its actual gallery and manifest are committed. Vesper Market still has visibly blocky bus and building silhouettes; this is a material replacement, not an overall art acceptance. Final combined revision must pass preflight and Windows export.
