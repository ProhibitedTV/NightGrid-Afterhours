extends RefCounted
## Immutable runtime batch prototypes. Keep exact authored dimensions and
## tessellation; never assign materials or modify geometry on these resources.
static var _meshes:Dictionary={}
static func mesh(kind:String)->Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var result:Mesh
	match kind:
		"box":
			var box:=BoxMesh.new()
			box.size=Vector3.ONE
			result=box
		"quad":
			var quad:=QuadMesh.new()
			quad.size=Vector2.ONE
			result=quad
		"cyl10","cyl16":
			var cyl:=CylinderMesh.new()
			cyl.top_radius=.5
			cyl.bottom_radius=.5
			cyl.height=1.0
			cyl.radial_segments=10 if kind=="cyl10" else 16
			result=cyl
		"leaf":
			var leaf:=SphereMesh.new()
			leaf.radius=.5
			leaf.height=1.0
			leaf.radial_segments=8
			leaf.rings=4
			result=leaf
		_:
			return null
	_meshes[kind]=result
	return result
