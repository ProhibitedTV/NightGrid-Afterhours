"""Dimensioned frontage option in HQ-local metres; pure Python for CI.

Retains the production 2.6 m employee door and original exterior collision
plane. Glazing fills actual wall openings, not overlays on opaque walls.
"""
FRONT_Z = -10.0
WALL_THICKNESS = .25
WALL_HEIGHT = 3.50
DOOR_HALF_WIDTH = 1.30
WINDOW_CENTERS = (-4.90, 4.90)
WINDOW_WIDTH = 3.20
SILL = .90
HEAD = 2.70
PANE_THICKNESS = .08

def front_wall_boxes(glazed=False):
    """Opaque wall boxes: center, size; no change to the central header."""
    boxes = []
    for x in WINDOW_CENTERS:
        if not glazed:
            boxes.append(((x,1.75,FRONT_Z),(7.20,WALL_HEIGHT,WALL_THICKNESS)))
            continue
        a,b = x-3.6,x+3.6
        left,right = x-WINDOW_WIDTH/2,x+WINDOW_WIDTH/2
        for lo,hi in ((a,left),(right,b)):
            boxes.append((((lo+hi)/2,WALL_HEIGHT/2,FRONT_Z),(hi-lo,WALL_HEIGHT,WALL_THICKNESS)))
        boxes.extend((
            ((x,SILL/2,FRONT_Z),(WINDOW_WIDTH,SILL,WALL_THICKNESS)),
            ((x,(HEAD+WALL_HEIGHT)/2,FRONT_Z),(WINDOW_WIDTH,WALL_HEIGHT-HEAD,WALL_THICKNESS)),
        ))
    return boxes

def window_boxes():
    """Transparent physical pane datums; no baked opaque receiver."""
    return [((x,(SILL+HEAD)/2,FRONT_Z),(WINDOW_WIDTH,HEAD-SILL,PANE_THICKNESS))
            for x in WINDOW_CENTERS]


def preview_scene():
    """Separate native editor scene; never add transparent meshes to bake receivers."""
    def vec(values):
        return "Vector3(" + ", ".join(f"{v:.6f}" for v in values) + ")"

    text = [
        '[gd_scene format=3]',
        '[ext_resource type="PackedScene" path="res://scenes/synaxis/ground_envelope.tscn" id="1"]',
        '[sub_resource type="StandardMaterial3D" id="Glass"]',
        'transparency = 1',
        'albedo_color = Color(0.53, 0.69, 0.74, 0.17)',
        'roughness = 0.15',
        '[sub_resource type="BoxMesh" id="PaneMesh"]',
        'material = SubResource("Glass")',
        'size = ' + vec(window_boxes()[0][1]),
        '[sub_resource type="BoxShape3D" id="PaneCollision"]',
        'size = ' + vec(window_boxes()[0][1]),
        '[sub_resource type="StandardMaterial3D" id="Frame"]',
        'albedo_color = Color(0.18, 0.23, 0.25, 1)',
        'metallic = 0.55',
        'roughness = 0.38',
        '[sub_resource type="BoxMesh" id="FrameMesh"]',
        'material = SubResource("Frame")',
        'size = Vector3(1, 1, 1)',
    ]
    walls = front_wall_boxes(True)
    for i, (_, size) in enumerate(walls):
        text += [f'[sub_resource type="BoxShape3D" id="Wall{i}"]', 'size = ' + vec(size)]
    text += [
        '[node name="GlazedFrontagePreview" type="Node3D"]',
        '[node name="Envelope" parent="." instance=ExtResource("1")]',
        '[node name="Frontage" type="Node3D" parent="."]',
    ]
    for i, (center, _) in enumerate(walls):
        name = f"OpaqueWall{i}"
        text += [
            f'[node name="{name}" type="StaticBody3D" parent="Frontage"]',
            'position = ' + vec(center),
            f'[node name="Collision" type="CollisionShape3D" parent="Frontage/{name}"]',
            f'shape = SubResource("Wall{i}")',
        ]
    for i, (center, size) in enumerate(window_boxes()):
        name = f"Window{i}"
        text += [
            f'[node name="{name}" type="StaticBody3D" parent="Frontage"]',
            'position = ' + vec(center),
            f'[node name="Pane" type="MeshInstance3D" parent="Frontage/{name}"]',
            'mesh = SubResource("PaneMesh")',
            'gi_mode = 0',
            'cast_shadow = 0',
            f'[node name="Collision" type="CollisionShape3D" parent="Frontage/{name}"]',
            'shape = SubResource("PaneCollision")',
        ]
        width, height, _ = size
        # Full sill/head and three vertical frame members. Frame overlaps
        # the edges of the clear opening, never the center employee lane.
        bars = [(0, y, 0, width+.10, .07, .18) for y in (-height/2,height/2)]
        bars += [(x, 0, 0, .065, height, .18) for x in (-width/2,0,width/2)]
        for j, (x,y,z,w,v,depth) in enumerate(bars):
            text += [
                f'[node name="Frame{j}" type="MeshInstance3D" parent="Frontage/{name}"]',
                'position = ' + vec((x,y,z)),
                'scale = ' + vec((w,v,depth)),
                'mesh = SubResource("FrameMesh")',
                'gi_mode = 0',
            ]
    # Editor preview only. The root envelope is still the exact isolated
    # bake scene; the sibling frontage is intentionally not a receiver.
    return "\n\n".join(text) + "\n"
