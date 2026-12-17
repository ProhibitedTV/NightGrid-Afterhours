extends RefCounted
## Retrofit for the existing Landing 04 portal. Coordinates use the original
## columns, header and counter faces. Append to the pier's static batches.
const Materials = preload("res://scripts/material_library.gd")
const Type = preload("res://assets/art/synaxis/DejaVuSansCondensed-Bold.ttf")
const ENAMEL := "QuayEnamel"
const DIFFUSER := "SeaGlass"
const CREAM := "PierLamps"
const BRONZE := "SafetyOchre"
const RAIL := "MarineSteel"
const RIB := "RoofSeams"

static func finishes() -> Dictionary:
	# Private instance of the existing city metal. Do not tint the shared source.
	var paint := Materials.surface("METAL",Color("144753")).duplicate() as StandardMaterial3D
	paint.metallic = .34
	paint.roughness = .53
	paint.clearcoat_enabled = true
	paint.clearcoat = .57
	paint.clearcoat_roughness = .17
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color("84f1e2")
	lens.emission_enabled = true
	lens.emission = Color("38dfcf")
	lens.emission_energy_multiplier = 2.6
	return {ENAMEL:paint,DIFFUSER:lens}

static func _type(pier: Node3D, copy: String, at: Vector3, scale_m: float, color: Color) -> void:
	var lettering := Label3D.new()
	lettering.name = "EnamelLettering"
	lettering.font = Type
	lettering.font_size = 96
	lettering.pixel_size = scale_m/96.0
	lettering.outline_size = 0
	lettering.modulate = color
	lettering.text = copy
	lettering.position = at
	lettering.double_sided = false
	lettering.visibility_range_end = 105
	lettering.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pier.add_child(lettering,true)

static func _strip(pier, key: String, at: Vector3, width: float, depth: float, height: float) -> void:
	var half := Vector3.RIGHT*width*.5
	pier._girder(key,at-half,at+half,depth*.5,height*.5)

static func _case(pier, at: Vector3, width: float, height: float, key: String) -> void:
	# Rolled perimeter trims, dark enamel back, recessed lens and drip edge.
	_strip(pier,ENAMEL,at,width,.12,height)
	for sign_value: float in [-1,1]:
		var rim := at+Vector3(0,sign_value*(height*.5-.025),.062)
		_strip(pier,RIB,rim,width,.05,.05)
		var side := at+Vector3(sign_value*(width*.5-.024),0,.065)
		pier._girder(RIB,side-Vector3.UP*height*.5,side+Vector3.UP*height*.5,.024,.026)
	_strip(pier,key,at+Vector3(0,-height*.5+.061,.073),width-.12,.022,.024)
	_strip(pier,RAIL,at+Vector3(0,height*.5+.014,.047),width+.08,.24,.035)

static func install(pier, floor_y: float, wall_z: float, counter_z: float) -> void:
	var face := Vector3(-29,floor_y+3.26,wall_z+.175)
	_case(pier,face,5.95,.86,DIFFUSER)
	_type(pier,"T I D E W A Y",face+Vector3(-.10,.025,.072),.47,Color("e7fdf4"))
	_type(pier,"04",face+Vector3(2.22,.025,.072),.72,Color("ffbd63"))
	# Three radius-bent tide lines in the left inset of the sign.
	for row in 3:
		for i in 16:
			var a := i/16.0
			var b := (i+1)/16.0
			var p := face+Vector3(-2.70+a*.74,.16-.13*row+.061*sin(TAU*a),.088)
			var q := face+Vector3(-2.70+b*.74,.16-.13*row+.061*sin(TAU*b),.088)
			pier._girder(DIFFUSER,p,q,.026,.021)
	for x: float in [-34.5,-23.5]:
		var left := x < -29.0
		var lens := DIFFUSER if left else CREAM
		var panel := Vector3(x,floor_y+3.06,wall_z+.145)
		_case(pier,panel,4.79,.75,lens)
		_type(pier,"01   DISPATCH" if left else "02   RECEIVING",panel+Vector3(0,.02,.073),.435,
			Color("affff2") if left else Color("ffe2af"))
		_hood(pier,Vector3(x,floor_y+2.71,wall_z),lens)
		# Face boards cover the concrete base only. Keep the existing stock,
		# wood tops, impact scripts and walkable circulation envelope.
		var base := Vector3(x,floor_y+.5,counter_z+1.105)
		_strip(pier,ENAMEL,base,4.13,.016,.966)
		for i in 25:
			var foot := base+Vector3((i-12)*.16,-.421,.023)
			pier._girder(RIB,foot,foot+Vector3.UP*.842,.012,.016)
		_strip(pier,RAIL,base+Vector3(0,-.425,.034),4.14,.05,.10)
		_strip(pier,BRONZE,base+Vector3(0,.441,.026),4.14,.037,.042)
		_strip(pier,lens,base+Vector3(0,.398,.035),4.02,.018,.026)
		# Shielded soffit splash. Both fixtures fade out before the mainland.
		var light := OmniLight3D.new()
		light.name = "DispatchSoffit" if left else "ReceivingSoffit"
		light.position = panel+Vector3(0,-.83,.57)
		light.light_color = Color("66fce7") if left else Color("ffb364")
		light.light_energy = 3.2
		light.omni_range = 5.7
		light.distance_fade_enabled = true
		light.distance_fade_begin = 32
		light.distance_fade_length = 15
		pier.add_child(light)

static func _hood(pier, origin: Vector3, lens: String) -> void:
	# Curved sheet rolled down from the fascia, with standing seams, two
	# cantilever brackets fixed to the columns and a recessed strip below.
	var span := Vector3.RIGHT*4.78
	for i in 12:
		var a := origin-span*.5+_profile(i/12.0)
		var b := origin-span*.5+_profile((i+1)/12.0)
		pier._quad(ENAMEL,a,a+span,b+span,b,Vector3.UP)
		var down := Vector3.DOWN*.028
		pier._quad(RAIL,a+down,a+span+down,b+span+down,b+down,Vector3.DOWN)
		for j in 9:
			var offset := span*j/8.0
			pier._girder(RIB,a+offset,b+offset,.019,.022)
	var edge := origin+_profile(1.0)
	_strip(pier,ENAMEL,edge,4.81,.105,.123)
	_strip(pier,lens,edge+Vector3(0,-.012,.055),4.72,.018,.034)
	_strip(pier,lens,origin+Vector3(0,-.14,.61),4.38,.116,.033)
	for side: float in [-1,1]:
		var mount := origin+Vector3(side*2.39,0,0)
		var tip := mount+_profile(1.0)
		pier._girder(RAIL,mount-Vector3.UP*.34,tip,.041,.039)
		pier._girder(RAIL,mount-Vector3.UP*.34,mount,.041,.038)

static func _profile(t: float) -> Vector3:
	return Vector3(0,-.07*t-.185*t*t*t,1.16*t)
