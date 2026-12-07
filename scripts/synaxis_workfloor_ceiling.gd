extends RefCounted
## Metric suspended ceiling schedule shared by all four employee floors.
## 600 x 1200 mm modules, symmetric perimeter infill and twenty recessed
## panels. Coordinate origin and heights match the retained 17 x 20 m tower.
## These are design dimensions, not a code-compliance certification.
const COLUMNS = 27
const ROWS = 16
const MODULE_X = .60
const MODULE_Z = 1.20
const FIELD_X = 16.20
const FIELD_Z = 19.20
const FINISHED_X = 16.55
const FINISHED_Z = 19.65
const TILE_Y = 3.31
const TILE_THICKNESS = .045
const GRID_WIDTH = .018
const LIGHT_COLUMNS = [3,8,13,18,23]
const LIGHT_ROWS = [1,5,10,14]

static func schedule() -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	for col in COLUMNS:
		for row in ROWS:
			var at := Vector3(-FIELD_X*.5+(col+.5)*MODULE_X,TILE_Y,-FIELD_Z*.5+(row+.5)*MODULE_Z)
			if col in LIGHT_COLUMNS and row in LIGHT_ROWS:
				rows.append({"material":"steel","at":at,"size":Vector3(MODULE_X-GRID_WIDTH,TILE_THICKNESS,MODULE_Z-GRID_WIDTH),"kind":"housing"})
				rows.append({"material":"light","at":at-Vector3.UP*.025,"size":Vector3(.52,.012,1.10),"kind":"diffuser"})
			else:
				rows.append({"material":"white","at":at,"size":Vector3(MODULE_X-GRID_WIDTH,TILE_THICKNESS,MODULE_Z-GRID_WIDTH),"kind":"tile"})
	# Continuous T-bars, under the tile faces. Cross tees stop at the
	# main rails so coplanar metal strips never overlap.
	var rail_y := TILE_Y-TILE_THICKNESS*.5-.006
	for col in range(COLUMNS+1):
		var x := -FIELD_X*.5+col*MODULE_X
		rows.append({"material":"steel","at":Vector3(x,rail_y,0),"size":Vector3(GRID_WIDTH,.012,FIELD_Z),"kind":"main_rail"})
	for row in range(ROWS+1):
		var z := -FIELD_Z*.5+row*MODULE_Z
		for col in COLUMNS:
			var x := -FIELD_X*.5+(col+.5)*MODULE_X
			rows.append({"material":"steel","at":Vector3(x,rail_y,z),"size":Vector3(MODULE_X-GRID_WIDTH,.012,GRID_WIDTH),"kind":"cross_tee"})
	# Perimeter infill has a real ceiling substrate rather than an open gap.
	var edge_x := (FINISHED_X-FIELD_X)*.5
	var edge_z := (FINISHED_Z-FIELD_Z)*.5
	for side in [-1.0,1.0]:
		rows.append({"material":"white","at":Vector3(side*(FIELD_X*.5+edge_x*.5),TILE_Y,0),"size":Vector3(edge_x,TILE_THICKNESS,FIELD_Z),"kind":"infill"})
		rows.append({"material":"white","at":Vector3(0,TILE_Y,side*(FIELD_Z*.5+edge_z*.5)),"size":Vector3(FINISHED_X,TILE_THICKNESS,edge_z),"kind":"infill"})
	return rows
