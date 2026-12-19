"""Dependency-free checks on shipped data, independent of the import cache."""
from pathlib import Path
import hashlib
import json
import struct
import unittest
import zlib


ROOT=Path(__file__).resolve().parents[1]
MODEL=ROOT/"assets/models/cascadia"
DATA=MODEL/"relief.bin"


class CascadiaLandscape(unittest.TestCase):
    def test_graph_and_seams(self):
        raw=DATA.read_bytes()
        region=ROOT/"tools/asset_refinement/regional_concept.json"
        canonical=region.read_text().replace("\r\n","\n")
        revisions={"cs1-"+hashlib.sha256(text.encode()).hexdigest()[:12]
                   for text in (canonical,canonical.replace("\n","\r\n"))}
        self.assertEqual(raw[:4],b"MBR3")
        self.assertIn(raw[4:20].decode(),revisions)
        payload=zlib.decompress(raw[24:])
        self.assertEqual(len(payload),struct.unpack_from("<I",raw,20)[0])
        tiles,stands,width,height=struct.unpack_from("<4I",payload)
        self.assertEqual((width,height),(1249,1569))
        self.assertGreater(tiles,1000)
        # The coast must return below the water plane before the end
        # of the measured grid, even where graph polygons continue.
        for side in (0,height-1):
            row=struct.unpack_from(f"<{width}e",payload,16+side*width*2)
            self.assertLess(max(row),-1.15)
        for y in range(height):
            for x in (0,width-1):
                self.assertLess(struct.unpack_from("<e",payload,16+2*(x+y*width))[0],-1.15)
        p=16+width*height*6
        shared={}
        seen=set()
        dense=0
        matches=0
        for _ in range(tiles):
            x,z,n=struct.unpack_from("<ffB",payload,p)
            self.assertIn(n,(33,65))
            self.assertNotIn((x,z),seen)
            seen.add((x,z))
            dense+=n==65
            stride=(n-1)//32
            p+=9
            for edge in (0,32):
                for j in range(33):
                    for u,v in ((edge,j),(j,edge)):
                        a=p+stride*(v*n+u)*6
                        y,i,k=struct.unpack_from("<hbb",payload,a)
                        elevation=y if n==65 else 2*y
                        cell=(int((x+1440)/7.5)+u,int((z+4320)/7.5)+v)
                        value=(elevation,i,k)
                        if cell in shared:
                            self.assertEqual(shared[cell],value,(x,z,cell))
                            matches+=1
                        shared[cell]=value
                        bed=struct.unpack_from("<e",payload,16+2*(cell[0]+cell[1]*width))[0]
                        if abs(bed+1.15)<1.4:
                            self.assertLess(abs(elevation*.005-bed),.002)
            if n==65:
                for base,step in [(0,1),(0,n),(n*(n-1),1),(n-1,n)]:
                    line=[struct.unpack_from("<h",payload,p+6*(base+j*step))[0] for j in range(n)]
                    self.assertTrue(all(2*line[j]==line[j-1]+line[j+1] for j in range(1,n,2)))
            p+=6*n*n
        self.assertGreater(matches,60000)
        self.assertTrue(0<dense<tiles*.15)
        counts=[0]*20
        for _ in range(stands):
            species,count=struct.unpack_from("<II",payload,p)
            self.assertLess(species,len(counts))
            counts[species]+=count
            p+=8+count*48
        self.assertTrue(all(counts))
        self.assertEqual(p,len(payload))

    def test_asset_parity(self):
        source=json.loads((MODEL/"SOURCE.json").read_text())
        for key in ("sand_01","forest_ground_04","brown_mud_03","bark_brown_02"):
            for file,meta in source["assets"][key]["inputs"].items():
                data=MODEL/file
                self.assertEqual(hashlib.sha256(data.read_bytes()).hexdigest(),meta["sha256"])
                self.assertIn("mipmaps/generate=true",Path(str(data)+".import").read_text())
        folder=MODEL/"range"
        manifest=json.loads((folder/"SOURCE.json").read_text())
        for name,digest in manifest["hashes"].items():
            self.assertEqual(hashlib.sha256((folder/name).read_bytes()).hexdigest(),digest)
        glb=(folder/"range.glb").read_bytes()
        model=json.loads(glb[20:20+struct.unpack_from("<I",glb,12)[0]])
        self.assertEqual({node["name"] for node in model["nodes"]},set(manifest["meshes"]))
        for mesh in model["meshes"]:
            for surface in mesh["primitives"]:
                self.assertTrue({"POSITION","NORMAL","TANGENT","TEXCOORD_0"}.issubset(surface["attributes"]))
        self.assertIn("meshes/generate_lods=true",(folder/"range.glb.import").read_text())


if __name__=="__main__":
    unittest.main()
