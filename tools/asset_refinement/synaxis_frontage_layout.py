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
