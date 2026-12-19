extends Node3D
## Permanent Assembly-only landscape. The road survey and dressing are baked
## together offline. No simulation tick, runtime scatter or tile I/O on travel.
const PATH = "res://assets/models/cascadia/"
const Bank = preload("res://scripts/botanical_bank.gd")
const SPECIES = ["grass_medium_01_3","grass_medium_01_4","grass_medium_01_7",
	"shrub_03_0","shrub_03_2","namaqualand_boulder_05_0","coast_land_rocks_04_0",
	"fir_sapling_0","cypress","tree_small_02_0","date_palm","shrub_01_0",
	"Redwood","Douglas","Sedge","Windthrow","Bedding","Outlet","Fern","Oak"]
const RANGES = [170,170,170,225,225,322,445,390,505,488,465,235,408,354,118,117,362,132,83,267]
const RANGE=preload("res://assets/models/cascadia/range/range.glb")
const FERN=preload("res://assets/models/polyhaven/fern_02/fern_02_2k.gltf")
const STEP = 7.5
const CELLS = 32
const SIDE = CELLS+1
const COUNT = SIDE*SIDE
var _models: Array[Mesh] = []
var _materials := {}
var _ground := ShaderMaterial.new()
var _grids:Dictionary={}
var _coarse:Dictionary={}
var _dense_count:=0
var stats := {}
# The same centimetre data and diagonal used for the visible terrain.
# All-seabed tiles are omitted by the relief baker.
const SEA = -1.15
var _beds := {}
func surface_y(at: Vector3) -> float:
	var cell := Vector2i(floori(at.x/(STEP*CELLS)),floori(at.z/(STEP*CELLS)))
	if not _beds.has(cell):
		return -3.8
	var h: PackedFloat32Array = _beds[cell]
	var dense:=h.size()>COUNT
	var cells:=CELLS*2 if dense else CELLS
	var step:=STEP*.5 if dense else STEP
	var side:=cells+1
	var u:=clampf(at.x/step-cell.x*cells,0.,cells)
	var v:=clampf(at.z/step-cell.y*cells,0.,cells)
	var x:=mini(floori(u),cells-1)
	var z:=mini(floori(v),cells-1)
	u-=x
	v-=z
	var a:=x+z*side
	if u+v<1.:
		return step*(h[a]*(1.-u-v)+h[a+1]*u+h[a+side]*v)
	return step*(h[a+side+1]*(u+v-1.)+h[a+1]*(1.-v)+h[a+side]*(1.-u))

func _grid(side:int,stride:int) -> PackedInt32Array:
	var indices:=PackedInt32Array()
	for row in range(0,side-1,stride):
		for col in range(0,side-1,stride):
			var a:=row*side+col
			var b:=a+stride
			var c:=a+stride*side
			indices.append_array(PackedInt32Array([a,b,c,b,c+stride,c]))
	return indices


# The existing save revision hashes the raw checkout. Only the baked
# payload can cross line endings. Recompute the alternate digest on a
# mismatch and verify both sides against the current graph source.
static func _survey_matches(baked: String, revision: String) -> bool:
	if baked == revision:
		return true
	var graph = preload("res://scripts/cascadia_graph.gd")
	var source := FileAccess.get_file_as_string(graph.source_path())
	if source.is_empty() or "cs1-"+source.sha256_text().left(12) != revision:
		return false
	var lf := source.replace("\r\n","\n")
	var other := lf if source != lf else lf.replace("\n","\r\n")
	return "cs1-"+other.sha256_text().left(12) == baked

func build(revision: String, sites: Dictionary = {}) -> void:
	var start := Time.get_ticks_msec()
	var file := FileAccess.open(PATH+"relief.bin",FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "MBR3" or not _survey_matches(file.get_buffer(16).get_string_from_ascii(), revision):
		push_error("Mismatched Cascadia survey. Rebuild the habitat data.")
		return
	var length := file.get_32()
	var data := file.get_buffer(file.get_length()-file.get_position()).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	if data.size()!=length:
		push_error("Invalid relief data")
		return
	var tiles := data.decode_u32(0)
	var stands := data.decode_u32(4)
	var width := data.decode_u32(8)
	var height := data.decode_u32(12)
	var offset := 16+width*height*2
	var seabed := Image.create_from_data(width,height,false,Image.FORMAT_RH,data.slice(16,offset))
	var mask:=Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,data.slice(offset,offset+width*height*4))
	offset+=width*height*4
	var sea := get_node("../../CascadiaBay") as MeshInstance3D
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/cascadia_bay.gdshader")
	water.set_shader_parameter("wind_sea",preload("res://assets/models/nightgrid/north_slip/wind_sea.png"))
	water.set_shader_parameter("shelf",ImageTexture.create_from_image(seabed))
	sea.material_override = water
	_ground.shader = preload("res://shaders/cascadia_land.gdshader")
	_ground.set_shader_parameter("ecology",ImageTexture.create_from_image(mask))
	_ground.set_shader_parameter("surveyed",true)
	for entry in [["meadow","aerial_grass_rock"],["shingle","rocky_trail"],["scarp","rock_face_03"],
			["duff","forest_ground_04"],["sand","sand_01"],["silt","brown_mud_03"]]:
		_maps(_ground,entry[0],entry[1])
	_grids[SIDE]=_grid(SIDE,1)
	_grids[65]=_grid(65,1)
	_coarse[3.75]=_grid(65,2)
	var loaded := Time.get_ticks_msec()
	for i in tiles:
		var side:=int(data[offset+8])
		if side!=SIDE and side!=65:
			push_error("Invalid regional tile")
			return
		_tile(data,offset,side)
		offset+=9+side*side*6
	var planted := Time.get_ticks_msec()
	for i in 12:
		_models.append(_model(i))
	_range_models()
	var totals := PackedInt32Array()
	totals.resize(SPECIES.size())
	for i in stands:
		var kind := data.decode_u32(offset)
		var count := data.decode_u32(offset+4)
		offset += 8
		var end := offset+count*48
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _models[kind]
		var rows := data.slice(offset,end).to_float32_array()
		offset = end
		# MultiMesh stands are spatially binned. Reject whole batches from
		# the pad check first and preserve all remote planting transforms.
		var town := Vector3.INF
		for center: Vector3 in sites.values():
			if absf(rows[3]-center.x)<238 and absf(rows[11]-center.z)<238:
				town=center
				break
		if town.is_finite():
			var written := 0
			for k in count:
				var dx := absf(rows[k*12+3]-town.x)
				var dz := absf(rows[k*12+11]-town.z)
				if maxf(dx,dz)<56.5 and minf(dx,dz)<25:
					continue
				if written!=k:
					for j in 12:
						rows[written*12+j]=rows[k*12+j]
				written+=1
			rows.resize(written*12)
			count=written
		if count==0:
			continue
		totals[kind] += count
		batch.instance_count = count
		batch.buffer = rows
		var view := MultiMeshInstance3D.new()
		view.multimesh = batch
		view.visibility_range_end = RANGES[kind]
		view.visibility_range_end_margin = 12.0
		if kind<3 or kind in [14,18]:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
	assert(offset == length)
	stats = {"tiles":tiles,"dense":_dense_count,"stands":stands,"counts":totals,"load_ms":loaded-start,
		"terrain_ms":planted-loaded,"plant_ms":Time.get_ticks_msec()-planted}
	print("CASCADIA LANDSCAPE ",stats)

func _tile(data: PackedByteArray,start:int,side:int) -> void:
	var dense:=side>SIDE
	var count:=side*side
	var step:=STEP*.5 if dense else STEP
	var unit:=.005 if dense else .01
	var morph:=PackedColorArray()
	if dense:
		morph.resize(count)
		_dense_count+=1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var masks := PackedVector2Array()
	var heights := PackedFloat32Array()
	points.resize(count)
	normals.resize(count)
	masks.resize(count)
	heights.resize(count)
	var x := data.decode_float(start)
	var z := data.decode_float(start+4)
	var base := start+9
	for i in count:
		var at := base+i*6
		var elevation := float(data.decode_s16(at))*unit
		heights[i] = elevation/step
		points[i] = Vector3((i%side)*step,elevation,floori(float(i)/side)*step)
		normals[i] = Vector3(-data.decode_s8(at+2),40,-data.decode_s8(at+3)).normalized()
		masks[i] = Vector2(data[at+4],data[at+5])/255.0
	var values := []
	values.resize(Mesh.ARRAY_MAX)
	values[Mesh.ARRAY_VERTEX] = points
	values[Mesh.ARRAY_NORMAL] = normals
	values[Mesh.ARRAY_TEX_UV] = masks
	values[Mesh.ARRAY_INDEX] = _grids[side]
	if dense:
		# Encode offset from the parent triangle. The two meshes share
		# the same border positions even while detail fades at distance.
		for i in count:
			var across:=(i%side)%2
			var down:=floori(float(i)/side)%2
			var delta:=down*side-across
			var shift:=step*(heights[i]-.5*(heights[i-delta]+heights[i+delta]))
			morph[i]=Color(clampf(.5+shift*3.,0.,1.),0.,0.,1.)
		values[Mesh.ARRAY_COLOR]=morph
	_beds[Vector2i(roundi(x/(STEP*CELLS)),roundi(z/(STEP*CELLS)))] = heights
	var patch := ArrayMesh.new()
	patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,values,[],_coarse if dense else {})
	var view := MeshInstance3D.new()
	view.mesh = patch
	view.material_override = _ground
	view.position = Vector3(x,0,z)
	add_child(view)
	var ground := StaticBody3D.new()
	ground.position = Vector3(x+STEP*CELLS*.5,0,z+STEP*CELLS*.5)
	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	shape.map_data = heights
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.scale = Vector3.ONE*step
	ground.add_child(collider)
	add_child(ground)

# Share finishes between every stand. The Blender pack is unpacked once
# and its temporary scene is released before the first simulation step.
func _range_models() -> void:
	var kit:=RANGE.instantiate()
	for i in range(12,18):
		var view:=kit.get_node(SPECIES[i]) as MeshInstance3D
		var mesh:=view.mesh.duplicate() as Mesh
		for slot in mesh.get_surface_count():
			var original:=mesh.surface_get_material(slot)
			mesh.surface_set_material(slot,_range_finish(original.resource_name))
		_models.append(mesh)
	kit.free()
	var source:=FERN.instantiate()
	var plant:=source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	_models.append(plant.mesh)
	source.free()
	_models.append(Bank.mesh_for("coast_oak",1))

func _range_finish(key:String) -> Material:
	if _materials.has(key):
		return _materials[key]
	if key in ["Bark","Bedrock"]:
		var surface:=ShaderMaterial.new()
		surface.shader=preload("res://shaders/cascadia_range.gdshader")
		var substrate:="rock_face_03" if key=="Bedrock" else "bark_brown_02"
		surface.set_shader_parameter("bluff",key=="Bedrock")
		surface.set_shader_parameter("pigment",_texture(substrate,"diff"))
		surface.set_shader_parameter("relief",_texture(substrate,"nor_gl"))
		surface.set_shader_parameter("arm",_texture(substrate,"arm"))
		surface.set_shader_parameter("bedding",preload("res://assets/models/cascadia/range/bedding.png"))
		_materials[key]=surface
	elif key in ["Needles","Rush"]:
		var foliage:=ShaderMaterial.new()
		foliage.shader=preload("res://shaders/cascadia_grove.gdshader")
		foliage.set_shader_parameter("spray",preload("res://assets/models/cascadia/range/needle.png"))
		foliage.set_shader_parameter("reed",key=="Rush")
		foliage.set_shader_parameter("range_m",118. if key=="Rush" else 362.)
		_materials[key]=foliage
	else:
		var stock:=StandardMaterial3D.new()
		stock.roughness=.78
		if key=="Cement":
			stock.albedo_color=Color("97988c")
			stock.albedo_texture=preload("res://assets/models/nightgrid/central_exchange_curb/textures/concrete_base_1k.jpg")
		elif key=="Iron":
			stock.albedo_color=Color("43352a")
			stock.metallic=.72
		else:
			assert(key=="Seed")
			stock.albedo_color=Color("795437")
		_materials[key]=stock
	return _materials[key]

func street_canopy() -> Mesh:
	return _models[9] if _models.size()>9 else null

func plaza_canopy() -> Mesh:
	# The campaign can reuse the licensed tree without loading regional terrain.
	return _model(SPECIES.find("tree_small_02_0"))

func _texture(key: String,channel: String) -> Texture2D:
	var suffix := "_1k.png" if channel=="alpha" else "_1k.jpg"
	return load(PATH+key+"_"+channel+suffix) as Texture2D

func _maps(material: ShaderMaterial,prefix: String,key: String) -> void:
	material.set_shader_parameter(prefix+"_color",_texture(key,"diff"))
	material.set_shader_parameter(prefix+("_normal" if prefix=="leaf" else "_n"),_texture(key,"nor_gl"))
	material.set_shader_parameter(prefix+"_arm",_texture(key,"arm"))

func _finish(key: String,kind: int) -> Material:
	if _materials.has(key):
		return _materials[key]
	if kind<5 or kind==11 or key.ends_with("leaves"):
		var leaf := ShaderMaterial.new()
		leaf.shader = preload("res://shaders/cascadia_leaf.gdshader")
		_maps(leaf,"leaf",key)
		leaf.set_shader_parameter("coverage",_texture(key,"alpha"))
		leaf.set_shader_parameter("reach",404.0 if kind==9 else (154.0 if kind>=3 else 85.0))
		leaf.set_shader_parameter("is_crown",kind==9)
		_materials[key] = leaf
	else:
		var solid := StandardMaterial3D.new()
		solid.albedo_texture = _texture(key,"diff")
		solid.normal_enabled = true
		solid.normal_texture = _texture(key,"nor_gl")
		solid.roughness_texture = _texture(key,"arm")
		solid.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		solid.ao_enabled = true
		solid.ao_texture = solid.roughness_texture
		solid.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if key.ends_with("twigs"):
			solid.cull_mode = BaseMaterial3D.CULL_DISABLED
			solid.albedo_color = Color("789c7a")
		elif kind in [5,6]:
			solid.albedo_color = Color("adbbc4")
		_materials[key] = solid
	return _materials[key]

func _model(kind: int) -> Mesh:
	var id: String = SPECIES[kind]
	if kind in [8,10]:
		return Bank.mesh_for(id,1)
	var scene := load(PATH+id+".glb") as PackedScene
	var root := scene.instantiate()
	var node := root as MeshInstance3D
	if node == null:
		node = root.find_children("*","MeshInstance3D",true,false)[0]
	var mesh := node.mesh
	for j in mesh.get_surface_count():
		var key := id.left(-2)
		if kind==7:
			key += "_branches" if j==0 else "_twigs"
		if kind==9:
			key += ["_branch","_leaves",""][j]
		mesh.surface_set_material(j,_finish(key,kind))
	root.free()
	return mesh
