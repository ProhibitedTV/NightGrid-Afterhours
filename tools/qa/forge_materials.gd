extends SceneTree
## Development-only derivation from exact registered maps. No runtime dependencies.
const TILES = ["brick_wall_001","blue_metal_plate"]
const INPUTS = {"diffuse":"diffuse_2k.jpg","nor_gl":"nor_gl_2k.png","rough":"rough_2k.png"}
const CHANNELS = ["color","normal","orm"]
const EDGE = 1024
const BORDER = 16
var folder := ""
var decoded := {}
var report := {"schema":1,"license":"CC0-1.0","materials":{},"trims":{},
	"channels":{"color":"RGB sRGB base color","normal":"RGB linear tangent OpenGL +Y",
	"orm":"linear R ambient occlusion, G roughness, B metalness"},
	"neutral":{"ao":1,"metalness":0,"emission":0,"height":0},
	"trim":{"gutter":BORDER,"interior_px":EDGE-2*BORDER,"left":TILES[0],"right":TILES[1]}}

func _initialize() -> void:
	if not OS.has_feature("editor") or not _test():
		push_error("Forge material contract failed")
		quit(1)
		return
	if "--forge-build" in OS.get_cmdline_user_args() and not _build():
		push_error("Forge material derivation failed")
		quit(1)
		return
	print("FORGE MATERIALS PASS maps=",decoded.size())
	quit(0)

func _normal(rgb: Color) -> Color:
	var v := Vector3(rgb.r,rgb.g,rgb.b)*2.0-Vector3.ONE
	v = v.normalized() if v.length_squared()>.0001 else Vector3.BACK
	return Color(.5+.5*v.x,.5+.5*v.y,.5+.5*v.z)

func _orm(roughness: float, ao := 1.0, exposed_metal := 0.0) -> Color:
	return Color(ao,roughness,exposed_metal)

# The host validates provenance before passing any optional scalar maps.
# Store height and emissive intensity separately from the ORM surface data.
func pack_masks(rough: Image, optional: Dictionary, allow_metal: bool) -> Dictionary:
	if not rough or rough.is_empty() or (not allow_metal and optional.has("metal")): return {}
	var size := rough.get_size()
	for name in optional:
		if name not in ["ao","metal","height","emission"] or not optional[name] is Image: return {}
		if optional[name].get_size()!=size: return {}
	var ao: Image = optional.get("ao")
	var metal: Image = optional.get("metal")
	var height: Image = optional.get("height")
	var emission: Image = optional.get("emission")
	var surface := Image.create(size.x,size.y,false,Image.FORMAT_RGB8)
	var extra: Image
	if height or emission:
		extra = Image.create(size.x,size.y,false,Image.FORMAT_RG8)
	for y in size.y:
		for x in size.x:
			var occlusion := ao.get_pixel(x,y).r if ao else 1.
			var exposed := metal.get_pixel(x,y).r if metal else 0.
			surface.set_pixel(x,y,_orm(rough.get_pixel(x,y).r,occlusion,exposed))
			if extra:
				extra.set_pixel(x,y,Color(height.get_pixel(x,y).r if height else 0.,
					emission.get_pixel(x,y).r if emission else 0.,0.))
	return {"orm":surface,"height_emission":extra}

func _test() -> bool:
	var tangent := _normal(Color(.5,.8,.9))
	var v := Vector3(tangent.r,tangent.g,tangent.b)*2.0-Vector3.ONE
	if v.y<=0 or not is_equal_approx(v.length(),1.) or not _normal(Color(.5,.5,.5)).is_equal_approx(Color(.5,.5,1)):
		return false
	if _orm(.32) != Color(1,.32,0) or _orm(.41,.8,1) != Color(.8,.41,1): return false
	var a := Image.create(4,4,false,Image.FORMAT_RGB8)
	var b := Image.create(4,4,false,Image.FORMAT_RGB8)
	a.fill(Color.RED)
	b.fill(Color.BLUE)
	var masks := pack_masks(a,{"ao":b,"metal":a,"height":a,"emission":b},true)
	if masks.orm.get_pixel(2,2)!=Color(0,1,1) or masks.height_emission.get_pixel(1,1)!=Color.RED: return false
	if not pack_masks(a,{"metal":a},false).is_empty(): return false
	if not pack_masks(a,{"ao":Image.create(2,2,false,Image.FORMAT_R8)},false).is_empty(): return false
	var sheet := _sheet([a,b],1)
	return sheet.get_size()==Vector2i(8,4) and sheet.get_pixel(3,1)==Color.RED and sheet.get_pixel(4,1)==Color.BLUE

func _input(id: String, channel: String, entry: Dictionary) -> Image:
	var expected := "assets/pbr/polyhaven/"+id+"_"+str(INPUTS[channel])
	if entry.file != expected: return null
	var path := ProjectSettings.globalize_path("res://").path_join(expected)
	if FileAccess.get_sha256(path)!=entry.sha256: return null
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()!=int(entry.bytes): return null
	file.close()
	var key := str(entry.sha256)+":"+channel
	if decoded.has(key): return decoded[key]
	var raw := Image.load_from_file(path)
	if not raw or raw.get_size()!=Vector2i(2048,2048): return null
	raw.convert(Image.FORMAT_RGB8)
	var small := Image.create(EDGE,EDGE,false,Image.FORMAT_RGB8)
	if channel == "diffuse":
		# Decode each texel to linear before averaging the 2x2 area.
		for y in EDGE:
			for x in EDGE:
				var u := 2*x
				var v := 2*y
				var sum := raw.get_pixel(u,v).srgb_to_linear()+raw.get_pixel(u+1,v).srgb_to_linear()
				sum += raw.get_pixel(u,v+1).srgb_to_linear()+raw.get_pixel(u+1,v+1).srgb_to_linear()
				small.set_pixel(x,y,(sum*.25).linear_to_srgb())
	else:
		raw.resize(EDGE,EDGE,Image.INTERPOLATE_BILINEAR)
		if channel=="rough":
			small = pack_masks(raw,{},false).orm
		else:
			for y in EDGE:
				for x in EDGE:
					small.set_pixel(x,y,_normal(raw.get_pixel(x,y)))
	decoded[key] = small
	return small

func _sheet(tiles: Array, gutter: int) -> Image:
	# Stretch the edge texels over a symmetric gutter without changing texel density.
	var edge: int = tiles[0].get_width()
	var out := Image.create(edge*tiles.size(),edge,false,Image.FORMAT_RGB8)
	var span := edge-2*gutter
	for i in tiles.size():
		var tile: Image = tiles[i]
		var base := i*edge
		out.blit_rect(tile,Rect2i(gutter,gutter,span,span),Vector2i(base+gutter,gutter))
		for j in gutter:
			for side in 2:
				var src := gutter if side==0 else edge-gutter-1
				var dst := j if side==0 else edge-j-1
				out.blit_rect(tile,Rect2i(src,gutter,1,span),Vector2i(base+dst,gutter))
		for j in gutter:
			for side in 2:
				var src := gutter if side==0 else edge-gutter-1
				var dst := j if side==0 else edge-j-1
				var strip := out.get_region(Rect2i(base,src,edge,1))
				out.blit_rect(strip,Rect2i(0,0,edge,1),Vector2i(base,dst))
	return out

func _record(img: Image) -> Dictionary:
	var data := img.save_png_to_buffer()
	if data.is_empty(): return {}
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	var digest := ctx.finish().hex_encode()
	var path := folder.path_join(digest+".png")
	if not FileAccess.file_exists(path):
		var stream := FileAccess.open(path,FileAccess.WRITE)
		if not stream: return {}
		stream.store_buffer(data)
		stream.close()
	if FileAccess.get_sha256(path)!=digest: return {}
	return {"sha256":digest,"bytes":data.size(),"px":[img.get_width(),img.get_height()]}

func _build() -> bool:
	folder = ProjectSettings.globalize_path("res://").path_join("qa-output/forge-materials")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	var src := ProjectSettings.globalize_path("res://").path_join("assets/pbr/polyhaven/SOURCE.json")
	var assets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src)).assets
	var layers := {"color":[],"normal":[],"orm":[]}
	report.engine = Engine.get_version_info().string
	for id in TILES:
		var item: Dictionary = assets[id]
		if item.license!="CC0 1.0" or item.page!="https://polyhaven.com/a/"+id: return false
		var outputs := {}
		var mapping := {"color":"diffuse","normal":"nor_gl","orm":"rough"}
		for key in CHANNELS:
			var source: String = mapping[key]
			var img := _input(id,source,item.files[source])
			if img==null: return false
			layers[key].append(img)
			outputs[key] = _record(img)
			if outputs[key].is_empty(): return false
		report.materials[id] = {"source":item.page,"originals":item.files,"outputs":outputs}
	for channel in CHANNELS:
		report.trims[channel] = _record(_sheet(layers[channel],BORDER))
		if report.trims[channel].is_empty(): return false
	var f := FileAccess.open(folder.path_join("report.json"),FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(report,"  ")+"\n")
	f.close()
	return true
