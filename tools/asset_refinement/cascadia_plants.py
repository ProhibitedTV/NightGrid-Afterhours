"""Build UV-preserving real-time mesh derivatives. Python 3.11 + numpy 2.4.
Run once against the official files, then --verify checks the staged assets.
All supplied maps are byte-identical. Leaves get their coverage in Godot.
"""
from pathlib import Path
import hashlib, json, struct, urllib.request, argparse, shutil
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
CACHE = ROOT / 'qa-output/cascadia/sources'
DEST = ROOT / 'assets/models/cascadia'
MODELS = {'grass_medium_01': [3,4,7], 'shrub_03': [0,2],
          'fir_sapling': [0], 'tree_small_02': [0], 'shrub_01': [0], 'namaqualand_boulder_05': [0], 'coast_land_rocks_04': [0]}
LANDSCAPE = {'forest_ground_04':'Rob Tuytel, Rico Cilliers','brown_mud_03':'Rob Tuytel',
             'bark_brown_02':'Rob Tuytel','sand_01':'Rob Tuytel'}
SURFACES = ['rocky_trail','aerial_grass_rock','rock_face_03',*LANDSCAPE]
AGENT = 'NightGrid-Afterhours/1.0 (Cascadia local asset build)'

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def receive(path, url):
    if not path.is_file():
        assert url.startswith(('https://dl.polyhaven.org/file/ph-assets/', 'https://api.polyhaven.com/files/'))
        with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': AGENT}), timeout=90) as response:
            path.write_bytes(response.read())

def intake(asset, record):
    path = CACHE / (asset+'.json')
    receive(path, 'https://api.polyhaven.com/files/'+asset)
    metadata = json.loads(path.read_bytes())
    if asset in MODELS:
        gltf = metadata['gltf']['1k']['gltf']
        items = {asset+'.gltf':gltf, **gltf['include']}
        if asset in ('shrub_03','grass_medium_01','shrub_01'):
            items['coverage'] = metadata['Alpha']['1k']['png']
        if asset=='tree_small_02':
            items['coverage']=metadata['leaves_alpha']['1k']['png']
    else:
        items = {key:metadata[key]['1k']['jpg'] for key in ['Diffuse','nor_gl','arm']}
    for name,item in items.items():
        src = CACHE / (name if name.endswith('.gltf') else Path(item['url']).name)
        receive(src,item['url'])
        assert src.stat().st_size==item['size'] and hashlib.md5(src.read_bytes()).hexdigest()==item['md5'],src
        record['inputs'][src.name] = dict(source=item['url'],sha256=sha(src))
        if src.suffix in ('.jpg','.png'):
            shutil.copyfile(src,DEST/src.name)

def reduce_rock(pos,normal,uv,faces,res):
    # Weld within UV charts only. Preserve source vertices either side of a chart cut.
    cell = np.column_stack((np.rint(pos*res/np.ptp(pos,axis=0).max()),np.floor(uv*8)))
    _,indices,inv = np.unique(cell,axis=0,return_index=True,return_inverse=True)
    faces = inv.reshape(-1)[faces]
    faces = faces[(faces[:,0]!=faces[:,1])&(faces[:,1]!=faces[:,2])&(faces[:,0]!=faces[:,2])]
    return pos[indices],normal[indices],uv[indices],faces

def reduce_needles(pos,normal,uv,faces,stride):
    # The exported fir consists of separate UV ribbons with 4 segments each.
    # Preserve the branch tubes. Collapse sampled ribbons to broad needle pairs.
    cuts = np.where(np.maximum.accumulate(faces.max(1))[:-1] <
                    np.minimum.accumulate(faces[::-1].min(1))[::-1][1:])[0]+1
    keep=[]
    count=0
    for patch in np.split(faces,cuts):
        if len(patch)!=8:
            keep.append(patch)
            continue
        count+=1
        if count%stride: continue
        v = np.unique(patch)
        if len(v)!=10:
            keep.append(patch)
            continue
        lo,hi = v[0:2],v[6:8]
        for pair in [lo,hi]:
            center = pos[pair].mean(axis=0)
            pos[pair] = center+(pos[pair]-center)*min(13,stride*2.1)
        pos[hi] += (pos[hi]-pos[lo])*1.15
        keep.append(np.array([[lo[1],lo[0],hi[0]],[lo[1],hi[0],hi[1]]]))
    return pos,normal,uv,np.concatenate(keep)

def leaf_clusters(asset,pos):
    """Sample the full canopy distribution. Fit double-sided cards within
    the scanned crown using the original leaf/twig atlas at each point.
    Keep the original trunk and branches as separate solid geometry."""
    tree = asset=='tree_small_02'
    random=np.random.default_rng(701)
    if not tree:
        # The source plate contains multiple plants. Use its leftmost bush.
        pos=pos[pos[:,0]<-2.19]
        pos[:,(0,2)]-=(pos[:,(0,2)].min(0)+pos[:,(0,2)].max(0))*.5
    num=1560 if tree else 116
    centers=pos[random.choice(len(pos),num,replace=False)]
    size=random.uniform(.12,.265,(num,1)) if tree else random.uniform(.061,.116,(num,1))
    uvs=[(.431,.013,.692,.373),(.196,.396,.469,.797),(.685,.397,.948,.72),(.732,.096,.916,.346)] if tree else [(.005,.002,.437,.57),(.012,.42,.409,.998),(.433,.006,.838,.45),(.06,.3,.415,.94)]
    out=[];nrm=[];tex=[];faces=[]
    for i,p in enumerate(centers):
        az=random.uniform(0,np.pi*2)
        tilt=random.uniform(-.4,1.24)
        side=np.array([np.cos(az),0,-np.sin(az)])
        up=np.array([np.sin(az)*np.sin(tilt),np.cos(tilt),np.cos(az)*np.sin(tilt)])
        normal=np.cross(side,up)
        width=size[i,0]*.46
        length=size[i,0]*(.62 if tree else .79)
        out.extend([p-side*width-up*length,p+side*width-up*length,
                    p+side*width+up*length,p-side*width+up*length])
        nrm.extend([normal]*4)
        u,v,r,b=uvs[i%len(uvs)]
        tex.extend([[u,b],[r,b],[r,v],[u,v]])
        k=4*i
        faces.extend([[k,k+1,k+2],[k,k+2,k+3]])
    return tuple(map(np.asarray,(out,nrm,tex,faces)))

def convert(asset, index):
    source = json.loads((CACHE/(asset+'.gltf')).read_bytes())
    raw = (CACHE/(asset+'.bin')).read_bytes()
    def array(i):
        a = source['accessors'][i]
        v = source['bufferViews'][a['bufferView']]
        assert 'byteStride' not in v
        size={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
        return np.frombuffer(raw, dtype={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']],
            offset=v.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*size).reshape(-1,size).copy()
    node=source['nodes'][index]
    assert not any(key in node for key in ('rotation','matrix','scale'))
    output = dict(asset={'version':'2.0','generator':'Cascadia habitat intake'},scenes=[{'nodes':[0]}],scene=0,
        nodes=[{'mesh':0,'name':node['name']}],meshes=[{'primitives':[]}],bufferViews=[],accessors=[])
    binary=bytearray()
    def pack(values,kind):
        start=len(binary)
        binary.extend(values.astype('<u4' if kind=='SCALAR' else '<f4').tobytes())
        i=len(output['bufferViews'])
        output['bufferViews'].append(dict(buffer=0,byteOffset=start,byteLength=len(binary)-start))
        accessor=dict(bufferView=i,componentType=5125 if kind=='SCALAR' else 5126,count=len(values),type=kind)
        if kind=='VEC3':
            accessor.update(min=values.min(0).tolist(),max=values.max(0).tolist())
        output['accessors'].append(accessor)
        return i
    counts=[]
    for j,primitive in enumerate(source['meshes'][node['mesh']]['primitives']):
        pos,norm,uv=[array(primitive['attributes'][attr]) for attr in ('POSITION','NORMAL','TEXCOORD_0')]
        faces=array(primitive['indices']).reshape(-1,3)
        original=len(faces)
        if asset=='shrub_01' or (asset=='tree_small_02' and j==1):
            pos,norm,uv,faces=leaf_clusters(asset,pos)
        elif asset=='tree_small_02':
            pos,norm,uv,faces=reduce_rock(pos,norm,uv,faces,30 if j==0 else 36)
        elif asset=='fir_sapling' and j==1:
            pos,norm,uv,faces=reduce_needles(pos,norm,uv,faces,6)
        elif asset in ('namaqualand_boulder_05','coast_land_rocks_04'):
            pos,norm,uv,faces=reduce_rock(pos,norm,uv,faces,22 if asset.startswith('nama') else 47)
        a,b,c=pos[faces].transpose(1,0,2)
        faces=faces[np.linalg.norm(np.cross(b-a,c-a),axis=1)>1e-11]
        used,remap=np.unique(faces.reshape(-1),return_inverse=True)
        assert len(used)>0 and np.isfinite(pos[used]).all() and np.isfinite(uv[used]).all()
        output['meshes'][0]['primitives'].append(dict(attributes={'POSITION':pack(pos[used],'VEC3'),
            'NORMAL':pack(norm[used],'VEC3'),'TEXCOORD_0':pack(uv[used],'VEC2')},indices=pack(remap,'SCALAR')))
        counts.append([original,len(faces)])
    output['buffers']=[{'byteLength':len(binary)}]
    doc=json.dumps(output,separators=(',',':')).encode()
    doc+=b' '*(-len(doc)%4)
    name=f'{asset}_{index}.glb'
    (DEST/name).write_bytes(struct.pack('<4s4I',b'glTF',2,28+len(doc)+len(binary),len(doc),0x4E4F534A)+doc+
        struct.pack('<I4s',len(binary),b'BIN\0')+binary)
    print(name,counts)
    return dict(file=name,source_node=node['name'],source_and_output_triangles=counts)

def build():
    CACHE.mkdir(exist_ok=True,parents=True)
    DEST.mkdir(parents=True,exist_ok=True)
    info={'license':'CC0-1.0','terms':'https://polyhaven.com/license',
          'pipeline':'tools/asset_refinement/cascadia_plants.py','assets':{}}
    for name in list(MODELS)+SURFACES:
        record={'page':'https://polyhaven.com/a/'+name,'inputs':{}}
        intake(name,record)
        record['models']=[convert(name,i) for i in MODELS.get(name,[])]
        info['assets'][name]=record
    for name,artist in {'fir_sapling':'Rico Cilliers, Rob Tuytel','tree_small_02':'Rico Cilliers',
            'shrub_01':'Rico Cilliers','shrub_03':'Rico Cilliers','grass_medium_01':'Rico Cilliers, Rob Tuytel',
            'coast_land_rocks_04':'Rob Tuytel, Rico Cilliers','namaqualand_boulder_05':'Dario Barresi, Jenelle van Heerden',
            'rock_face_03':'Dario Barresi, Rico Cilliers','rocky_trail':'Amal Kumar',
            'aerial_grass_rock':'Rob Tuytel',**LANDSCAPE}.items():
        info['assets'][name]['creators']=artist
    info['outputs']={p.name:sha(p) for p in sorted(DEST.iterdir()) if p.suffix in ('.glb','.png','.jpg')}
    manifest=DEST/'SOURCE.json'
    if manifest.exists() and any(info['assets'][k]['inputs']!=v['inputs']
                                 for k,v in json.loads(manifest.read_text())['assets'].items()):
        raise ValueError('Source changed. Review asset hashes before refreshing the manifest.')
    manifest.write_text(json.dumps(info,indent=2)+'\n')

def landscape():
    manifest=DEST/'SOURCE.json'
    info=json.loads(manifest.read_text())
    for name,artist in LANDSCAPE.items():
        record={'page':'https://polyhaven.com/a/'+name,'inputs':{},'models':[],'creators':artist}
        intake(name,record)
        if name in info['assets'] and record!=info['assets'][name]:
            raise ValueError("Input hash change: "+name)
        info['assets'][name]=record
        for file in record['inputs']:
            info['outputs'][file]=sha(DEST/file)
    manifest.write_text(json.dumps(info,indent=2)+'\n')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--verify',action='store_true')
    parser.add_argument('--landscape',action='store_true')
    args=parser.parse_args()
    if args.landscape:
        landscape()
    elif args.verify:
        info=json.loads((DEST/'SOURCE.json').read_text())
        for name,digest in info['outputs'].items():
            assert sha(DEST/name)==digest,name
        print(len(info['outputs']),'habitat assets verified')
    else:
        build()
