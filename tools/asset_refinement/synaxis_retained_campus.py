"""Recover the creator-approved retained-core campus from PR #462.

Coordinates in HQ-local metres, pinned to 467c34ace01cfac0020f968dbd3753d7c872eb87.
No production geometry or save changes. Reuse current baked tower and open its
east wall at the actual corridor; do not replace the tower/lift/mission core.
"""
PODIUM = (8.5, -5.5, 29.5, 24.5)
BREAKROOM = (17.0, 17.5, 29.5, 24.5)
PARTY_OFFSET = (27.2, 0, 14.45)
PORTAL = (3.35, 5.65)
PORTAL_HEIGHT = 2.55
WALL_EDGES = [[[8.5,-5.5],[29.5,-5.5]],[[29.5,-5.5],[29.5,24.5]],[[29.5,24.5],[8.5,24.5]],[[8.5,10],[8.5,24.5]],[[8.5,3.25],[11,3.25]],[[13,3.25],[22,3.25]],[[24,3.25],[29.5,3.25]],[[19,-5.5],[19,3.25]],[[8.5,6.25],[10,6.25]],[[12,6.25],[14,6.25]],[[14,6.25],[14,24.5]],[[17,6.25],[21,6.25]],[[23,6.25],[29.5,6.25]],[[17,6.25],[17,19.5]],[[17,21.5],[17,24.5]],[[17,17.5],[29.5,17.5]]]
ROOM_HEADERS = ((12,3.25),(23,3.25),(11,6.25),(22,6.25))

def east_wall_boxes(campus=False):
    if not campus:
        return [((8.50,1.75,0),(.25,3.50,20.00))]
    lo,hi=PORTAL
    return [
        ((8.5,1.75,(-10+lo)/2),(.25,3.5,lo+10)),
        ((8.5,1.75,(hi+10)/2),(.25,3.5,10-hi)),
        ((8.5,(PORTAL_HEIGHT+3.5)/2,(lo+hi)/2),(.25,3.5-PORTAL_HEIGHT,hi-lo)),
    ]

def annex_boxes():
    x0,z0,x1,z1=PODIUM
    result=[("CampusFloor",((x0+x1)/2,-.15,(z0+z1)/2),(x1-x0,.30,z1-z0),"Stone"),
            ("CampusCeiling",((x0+x1)/2,3.50,(z0+z1)/2),(x1-x0,.30,z1-z0),"White")]
    for a,b in WALL_EDGES:
        result.append(("CampusWalls",((a[0]+b[0])/2,1.675,(a[1]+b[1])/2),
                       (max(abs(b[0]-a[0]),.16),3.35,max(abs(b[1]-a[1]),.16)),"White"))
    for x,z in ROOM_HEADERS:
        result.append(("CampusWalls",(x,2.925,z),(2,.85,.16),"White"))
    result.append(("CampusWalls",(17,2.925,20.5),(.16,.85,2),"White"))
    return result
