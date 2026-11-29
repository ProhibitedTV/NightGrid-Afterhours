extends Node3D
## Stream-owned local mist. No simulation, global density, or extra lights.
## Allocate the noise/volume only when a Forward+ consumer activates it.
const PERIOD := 48.0
const SIZE := Vector3(3.3, 1.8, 10.5)
const DENSITY := 0.085
static var _noise_texture: NoiseTexture3D
var active := false
var animate := false
var _volume: FogVolume
var _material: FogMaterial
var _phase := 0.0
var _tick := 0.0

static func gameplay_allowed(profile: String, fog: bool, forward: bool, distance_squared: float, was_active: bool) -> bool:
	# Cinematic is an explicit opt-in. Hysteresis prevents renderer
	# reconfiguration at the edge of the alley's neighborhood.
	return profile == "cinematic" and fog and forward and distance_squared <= (34.0 * 34.0 if was_active else 28.0 * 28.0)

func _ready() -> void:
	set_process(false)

func set_active(value: bool, motion: bool = true) -> void:
	if value == active and motion == animate:
		return
	active = value
	animate = motion
	if active and _volume == null:
		_build_volume()
	if is_instance_valid(_volume):
		_volume.visible = active
	set_process(active and animate)

func _build_volume() -> void:
	if _noise_texture == null:
		var noise := FastNoiseLite.new()
		noise.seed = 522
		noise.frequency = 0.10
		_noise_texture = NoiseTexture3D.new()
		_noise_texture.width = 32
		_noise_texture.height = 32
		_noise_texture.depth = 32
		_noise_texture.noise = noise
		_noise_texture.seamless = true
	_material = FogMaterial.new()
	_material.albedo = Color("b1c1cb")
	_material.density = DENSITY
	_material.density_texture = _noise_texture
	_volume = FogVolume.new()
	_volume.name = "DriftingMistVolume"
	_volume.size = SIZE
	_volume.material = _material
	add_child(_volume)
	_apply_phase()

func _process(delta: float) -> void:
	_phase = fposmod(_phase + minf(delta, 0.1), PERIOD)
	_tick += delta
	# One small volume, no texture regeneration. Slow 10 Hz movement
	# is sufficient for this atmosphere and avoids per-frame setter churn.
	if _tick >= 0.1:
		_tick = 0.0
		_apply_phase()

func _apply_phase() -> void:
	var cycle := _phase * TAU / PERIOD
	_volume.position = Vector3(sin(cycle) * 0.34, sin(cycle * 2.0) * 0.08, sin(cycle) * 0.62)
	_material.density = DENSITY + sin(cycle * 2.0) * 0.012
