"""Audit the shipped relief, not a rasterized approximation of the regional atlas."""
from pathlib import Path
import argparse
import hashlib
import json
import struct
import zlib

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
QA = ROOT / "qa-output/cascadia"
SEA = -1.15
STEP = 7.5
ORIGIN = (-1440., -4320.)
SPECIES = ("grass3","grass4","grass7","scrub3","scrub2","boulder","shelf",
           "fir","cypress","broadleaf","palm","shrub","redwood","douglas",
           "reed","snag","ledge","drain","fern","oak")


def drainage(height):
    """Steepest descending of eight neighbours, no wrap or invented outfalls."""
    rows, cols = height.shape
    padded = np.pad(height, 1, mode="edge")
    dest = np.zeros_like(height, dtype=np.int32)
    slope = np.zeros_like(height)
    for i, j in ((-1,0),(1,0),(0,-1),(0,1),(-1,-1),(-1,1),(1,-1),(1,1)):
        val = padded[1+i:rows+1+i,1+j:cols+1+j]
        grade = (height-val)/(STEP*np.hypot(i,j))
        use = grade > slope
        slope[use] = grade[use]
        dest[use] = i*cols+j
    dest[height <= SEA] = 0
    dest[[0,-1],:] = 0
    dest[:,[0,-1]] = 0
    dest = dest.ravel()+np.arange(height.size, dtype=np.int32)
    # Topological reduction. Accumulate each cell exactly once, including
    # drainage terminating in an inland depression.
    rank = np.bincount(dest,minlength=dest.size)
    area = (height.ravel()>SEA).astype(np.float32)
    ready = np.flatnonzero(rank==0)
    while ready.size:
        d = dest[ready]
        np.add.at(area,d,area[ready])
        np.subtract.at(rank,d,1)
        ready = np.unique(d[rank[d]==0])
    outlets = dest.copy()
    for _ in range(24):
        step = outlets[outlets]
        if np.array_equal(step,outlets):
            break
        outlets = step
    return area.reshape(height.shape),outlets.reshape(height.shape),slope


def signed_distance(land):
    a = cv2.distanceTransform(land.astype("u1"),cv2.DIST_L2,cv2.DIST_MASK_PRECISE)
    b = cv2.distanceTransform((~land).astype("u1"),cv2.DIST_L2,cv2.DIST_MASK_PRECISE)
    return (a-b-np.where(land,.5,-.5)).astype("f")*STEP


def sample(h,x,z):
    u=(x-ORIGIN[0])/STEP
    v=(z-ORIGIN[1])/STEP
    i=np.clip(np.floor(u).astype(int),0,h.shape[1]-2)
    j=np.clip(np.floor(v).astype(int),0,h.shape[0]-2)
    u,v=u-i,v-j
    return np.where(u+v<1,h[j,i]*(1-u-v)+h[j,i+1]*u+h[j+1,i]*v,
                    h[j+1,i+1]*(u+v-1)+h[j,i+1]*(1-v)+h[j+1,i]*(1-u))


def field_map(output,survey,height,area,ends,slope,xyz,patches,seen):
    """Write a self-contained numerical inspection sheet. North is -Z."""
    import base64
    template=Path(__file__).with_name("cascadia_inspector.html").read_text(encoding="utf8")
    # PNG is a lossless data carrier. Keep the packed channels opaque RGB.
    def encode(*channels):
        data=np.stack(channels[::-1],axis=-1).astype("u1")
        ok,png=cv2.imencode(".png",data,[cv2.IMWRITE_PNG_COMPRESSION,8])
        assert ok
        return base64.b64encode(png).decode("ascii")

    cm=np.rint(height*100).astype("i2").view("u2")
    plants=xyz[~np.isin(xyz[:,3],[5,6,15,16,17])]
    # 8x8 samples form a 60 m density bin. Baked before pad rejection.
    c,r=np.floor((plants[:,[0,2]]-ORIGIN)/(8*STEP)).astype(int).T
    bins=np.zeros(((height.shape[0]+7)//8,(height.shape[1]+7)//8),dtype=int)
    np.add.at(bins,(r,c),1)
    accumulated=np.clip(area,0,32767).astype("u2")
    packed=accumulated+(ends.astype("u2")<<15)
    geo=dict(origin=ORIGIN,step=STEP,sea=SEA,sites=survey["sites"],revision=survey["revision"],
             roads=[[[round(x,1),round(z,1)] for x,y,z in road["points"]] for road in survey["roads"]],
             patches=patches,plants=bins.tolist(),
             bed=encode(cm&255,cm>>8,seen*255),
             flow=encode(packed&255,packed>>8,np.rint(np.arctan(slope)*180/np.pi)))
    template=template.replace("/*BED*/",geo.pop("bed")).replace("/*FLOW*/",geo.pop("flow"))
    output.write_text(template.replace("/*SURVEY*/",json.dumps(geo,separators=(",",":"))),encoding="utf8")


def inspect(path,survey,atlas=None):
    raw=path.read_bytes()
    baked=raw[4:20].decode()
    if baked!=survey["revision"]:
        lf=(ROOT/"tools/asset_refinement/regional_concept.json").read_text(encoding="utf8")
        keys={"cs1-"+hashlib.sha256(t.encode()).hexdigest()[:12] for t in (lf,lf.replace("\n","\r\n"))}
        assert {baked,survey["revision"]}==keys,"Re-survey the live graph before reporting"
    ver=raw[:4]
    assert ver in (b"MBR2",b"MBR3")
    buf=zlib.decompress(raw[24:])
    assert len(buf)==int.from_bytes(raw[20:24],"little")
    tiles,stands,w,h=struct.unpack_from("<4I",buf)
    if ver==b"MBR2":
        mask=np.frombuffer(buf,"u1",w*h,16).reshape(h,w)/255*5-4
        pos=16+w*h
    else:
        mask=np.frombuffer(buf,"<f2",w*h,16).astype("f").reshape(h,w)
        pos=16+w*h*6
    height=np.full((h,w),-3.8,"f")
    seen=np.zeros((h,w),bool)
    normals=np.zeros((h,w,2),"i1")
    seam=0
    patches=[]
    fine=0
    for _ in range(tiles):
        x,z=struct.unpack_from("<2f",buf,pos)
        pos+=8
        n=33
        if ver==b"MBR3":
            n=buf[pos]
            pos+=1
            assert n in (33,65)
            fine+=n==65
            if n==65:
                patches.append((x,z))
        step=(n-1)//32
        record=np.frombuffer(buf,"u1",n*n*6,pos).reshape(n,n,6)
        pos+=n*n*6
        row=round((z-ORIGIN[1])/STEP)
        col=round((x-ORIGIN[0])/STEP)
        sl=np.s_[row:row+33,col:col+33]
        grid=record[::step,::step]
        ys=grid[:,:,:2].copy().view("<i2").reshape(33,33).astype("f")*(.005 if step==2 else .01)
        slopes=grid[:,:,2:4].view("i1")
        overlap=seen[sl]
        seam+=int(overlap.sum())
        assert np.array_equal(height[sl][overlap],ys[overlap]),(x,z)
        assert np.array_equal(normals[sl][overlap],slopes[overlap])
        height[sl]=ys
        normals[sl]=slopes
        seen[sl]=True
    counts={}
    records=[]
    for _ in range(stands):
        kind,num=struct.unpack_from("<II",buf,pos)
        pos+=8
        data=np.frombuffer(buf,"<f4",num*12,pos).reshape(num,12)
        pos+=num*48
        assert np.isfinite(data).all()
        key=SPECIES[kind]
        counts[key]=counts.get(key,0)+num
        records.append(np.column_stack([data[:,3],data[:,7],data[:,11],np.full(num,kind)]))
    assert pos==len(buf)
    xyz=np.concatenate(records)
    gap=xyz[:,1]-sample(height,xyz[:,0],xyz[:,2])
    wet=height<SEA
    coast=signed_distance(~wet)
    area,outlet,slope=drainage(height)
    ends=height.ravel()[outlet]<=SEA
    if atlas:
        field_map(atlas,survey,height,area,ends,slope,xyz,patches,seen)
    tide=seen & (np.abs(height-SEA)<1.35)
    mismatch=np.abs(mask-height)[tide]
    result=dict(revision=survey["revision"],sha256=hashlib.sha256(raw).hexdigest(),
        tiles=tiles,detail_tiles=fine,duplicate_samples_equal=seam,stands=stands,
        baked_counts=counts,anchors_above_coarse_surface_10cm=int(sum(gap>.1)),
        anchors_deeper_than_1m=int(sum(gap < -1)),land_km2=float((~wet).sum()*STEP**2/1e6),
        max_height_m=float(height.max()),intertidal_mask_p95_m=float(np.percentile(mismatch,95)),
        shoreline_edges=int((wet[1:]!=wet[:-1]).sum()+(wet[:,1:]!=wet[:,:-1]).sum()),
        steep_cells=int((slope>.75).sum()),downhill_to_sea_pct=float(100*ends[~wet].mean()),
        largest_catchment_km2=float(area.max()*STEP**2/1e6),
        reference_grid_m=STEP,settlements={},roads=[])
    for key,(x,z) in survey["sites"].items():
        j,i=round((z-ORIGIN[1])/STEP),round((x-ORIGIN[0])/STEP)
        block=height[j-40:j+41,i-40:i+41]
        roots=np.hypot(xyz[:,0]-x,xyz[:,2]-z)<300
        pad=height[j-6:j+7,i-6:i+7]
        result["settlements"][key]=dict(anchor_m=[x,z],relief_600m=[float(block.min()),float(block.max())],
            bed_under_pad_m=[float(pad.min()),float(pad.max())],water_fraction=float((block<SEA).mean()),
            nearest_coast_m=float(abs(coast[j,i])),baked_anchors_300m=int(roots.sum()),
            local_flow_cells=int(area[j-40:j+41,i-40:i+41].max()))
    for road in survey["roads"]:
        p=np.array(road["points"])
        bed=sample(height,p[:,0],p[:,2])
        gap=p[:,1]-bed
        result["roads"].append(dict(link=[road["from"],road["to"]],stations=len(p),
            length_m=float(np.linalg.norm(np.diff(p,axis=0),axis=1).sum()),
            submerged_stations=int((bed<SEA).sum()),min_deck_gap_m=float(gap.min()),
            max_grade=float(np.max(abs(np.diff(p[:,1]))/np.linalg.norm(np.diff(p[:,::2],axis=0),axis=1)))))
    return result


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("report",type=Path)
    parser.add_argument("--relief",type=Path,default=ROOT/"assets/models/cascadia/relief.bin")
    parser.add_argument("--atlas",type=Path,help="interactive reference-grid inspector HTML")
    opt=parser.parse_args()
    result=inspect(opt.relief,json.loads((QA/"survey.json").read_text()),opt.atlas)
    opt.report.write_text(json.dumps(result,indent=2)+"\n")
    print("SURVEY PASS", result["tiles"],result["stands"],result["sha256"])
