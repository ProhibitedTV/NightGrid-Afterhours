"""Compare native urban_review.ps1 runs. Only timings taken without image readbacks count.

py -3.11 tools/qa/urban_compare.py qa-output/urban/before qa-output/urban/after --html qa-output/urban/index.html
py -3.11 tools/qa/urban_compare.py qa-output/urban/before qa-output/urban/after --mode timing
"""
import argparse
import csv
import json
import math
import os
from pathlib import Path
from urllib.parse import quote

CITY = 'brickwater glassline vesper-market north-quay west-docks afterhours horizon-gardens southworks'.split()
TOWNS = 'ironhaven silica-valley redwood-heights ashford saltmere delta-junction'.split()
SETTINGS = 'args engine method driver gpu seed size scale physics_hz ssr ssao fog glow'.split()


def shots(area):
    city = area == 'campaign'
    labels = 'day dusk night wet detail walk driver-height skyline'.split() + ['interior' if city else 'display']
    files = [f'{place}-{label}.jpg' for place in (CITY if city else TOWNS) for label in labels]
    if city:
        files.extend(f'exchange-{pose}-{state}.jpg' for pose in ('avenue', 'curb') for state in ('dry', 'wet'))
    return files


def metadata(folder, area, mode):
    source = json.loads((folder / 'source.json').read_text(encoding='utf-8-sig'))
    info = json.loads((folder / 'review.json').read_text(encoding='utf-8'))
    if (source['area'] != area or source['mode'] != mode or not source['revision']
            or f'--urban-{mode}' not in info['args'] or ('--cascadia-assembly' in info['args']) != (area == 'regional')
            or info['method'] != 'forward_plus' or info['driver'] != 'vulkan' or info['scale'] != 1
            or info['size'] != '(1920, 1080)' or info['physics_hz'] != 60):
        raise ValueError(f'Unexpected capture settings at {folder}')
    return source, info


def inspect_shots(folder, area, info):
    expected = set(shots(area))
    if set(info['shots']) != expected or {path.name for path in folder.glob('*.jpg')} != expected:
        raise ValueError(f'Incomplete or mixed shot set at {folder}')
    for name, view in info['shots'].items():
        wet = name.endswith('-wet.jpg')
        if (view['weather'] != ('rain' if wet else 'clear') or abs(view['film'] - (.74 if wet else 0)) > .002
                or len(view['eye']) != 3 or len(view['aim']) != 3 or view['eye'] == view['aim']):
            raise ValueError(f'Invalid view at {folder / name}')
        with (folder / name).open('rb') as f:
            if f.read(2) != b'\xff\xd8' or f.seek(-2, 2) < 2 or f.read(2) != b'\xff\xd9':
                raise ValueError(f'Truncated JPEG at {folder / name}')


def quantiles(values):
    ordered = sorted(values)
    if not ordered or any(t < 0 or not math.isfinite(t) for t in ordered):
        raise ValueError('Nonfinite, negative or empty timing series')
    return [ordered[math.ceil(len(ordered) * p) - 1] for p in (.5, .95, .99, 1)]


def rows(path):
    with path.open(encoding='utf-8', newline='') as f:
        return list(csv.DictReader(f))


def metrics(folder, area, info, lap):
    trace = rows(folder / f'lap{lap}.csv')
    stages = rows(folder / f'stream{lap}.csv')
    route = info[f'lap{lap}']
    wall = [float(r['wall_ms']) for r in trace]
    if (len(trace) != route['frames'] or len(trace) < 60 or min(wall) <= 0 or not stages
            or route['distance_m'] < (127 if area == 'campaign' else 98)
            or route['weather'] != 'rain' or abs(route['film'] - .74) > .002):
        raise ValueError(f'Incomplete drive {folder} lap {lap}')
    peak = trace[wall.index(max(wall))]
    result = {
        **route, 'wall_ms': quantiles(wall), 'peak_at_xz': [float(peak[k]) for k in ('x', 'z')],
        'over_16.67_ms': sum(t > 1000/60 for t in wall), 'over_33.33_ms': sum(t > 1000/30 for t in wall),
        'unfocused': sum(not int(r['focus']) for r in trace),
        'pipeline_delta': int(trace[-1]['pipelines']) - int(trace[0]['pipelines']),
        'stream_steps': sum(int(r['stream_stage_steps']) for r in stages),
        'peak_stage_ms': max(float(r['stream_build_ms']) for r in stages),
        'peak_engine_static_MiB': round(max(int(r['static_bytes']) for r in trace) / 2**20, 1),
        'peak_engine_video_MiB': round(max(int(r['video_bytes']) for r in trace) / 2**20, 1)
    }
    for name in ('render_cpu_ms', 'gpu_ms', 'draws'):
        values = [float(r[name]) for r in trace]
        result[name] = quantiles(values) if any(values) else None
    return result


def compare(folders, area, mode, gallery):
    pairs = [metadata(path, area, mode) for path in folders]
    sources, reports = zip(*pairs)
    for key in SETTINGS:
        if reports[0][key] != reports[1][key]:
            raise ValueError(f'Unmatched {key} in {area}')
    if sources[0]['script_sha256'] != sources[1]['script_sha256']:
        raise ValueError(f'Different capture script in {area}')
    result = {'revisions': [s['revision'] for s in sources], 'ready_ms': [r['ready_ms'] for r in reports]}
    if mode == 'timing':
        result['quantiles'] = ['p50', 'p95', 'p99', 'max']
        for stage, path, info in zip(('before', 'after'), folders, reports):
            result[stage] = [metrics(path, area, info, n) for n in range(2)]
        return result
    for path, info in zip(folders, reports):
        inspect_shots(path, area, info)
    for file in shots(area):
        view = reports[0]['shots'][file]
        if reports[1]['shots'][file] != view:
            raise ValueError(f'Unmatched camera or environment for {file}')
        if gallery:
            # The first survey used the generic shop name for this civic lot.
            subject = "Eastside Fire 4" if file.startswith("horizon-gardens-") else view["subject"]
            gallery[1].append(dict(name=file[:-4], subject=subject, hour=view['hour'], weather=view['weather'],
                                   paths=[quote(Path(os.path.relpath(path / file, gallery[0].parent)).as_posix())
                                          for path in folders]))
    result['matched_views'] = len(shots(area))
    return result


HTML = """<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Cascadia • Native comparison</title>
<style>
body{margin:2vw auto;width:94vw;background:#101517;color:#e7efef;font:16px system-ui}
header,footer{display:flex;flex-wrap:wrap;gap:1rem;align-items:center;margin:1rem 0}
button,select{font:inherit;color:inherit;background:#233037;border:1px solid #466974;border-radius:5px;padding:.42rem}
#screen{position:relative;display:grid;background:#222}img{width:100%;grid-area:1/1}
#screen.split{grid-template-columns:1fr 1fr;gap:4px}#screen.split img{grid-area:auto;clip-path:none!important}
input{flex:1;accent-color:#87d2c8}strong{letter-spacing:.07em}span{color:#b8cecd}
</style>
<header><strong>CASCADIA</strong><button id="prev" aria-label="Previous">←</button>
<select id="picker" aria-label="Camera"></select><button id="next" aria-label="Next">→</button>
<button id="layout">Side by side</button><span id="details"></span></header>
<div id="screen"><img id="old" alt="Before"><img id="current" alt="After"></div>
<footer>Before<input type="range" id="divider" aria-label="Reveal before" value="50">After</footer>
<script>
const pairs = __PAIRS__;
const el = name => document.getElementById(name);
const picker = el('picker');
pairs.forEach((v,i)=>picker.add(new Option(v.name,i)));
function show(i){
    picker.selectedIndex=(i+pairs.length)%pairs.length;
    const v=pairs[picker.selectedIndex];
    el('details').textContent=[v.subject,v.hour+' h',v.weather].join(' · ');
    el('old').src=v.paths[0];el('current').src=v.paths[1];
}
picker.onchange=()=>show(picker.selectedIndex);
el('prev').onclick=()=>show(picker.selectedIndex-1);
el('next').onclick=()=>show(picker.selectedIndex+1);
el('divider').oninput=()=>el('current').style.clipPath='inset(0 0 0 '+el('divider').value+'%)';
el('layout').onclick=()=>{
    const split=el('screen').classList.toggle('split');
    el('layout').textContent=split?'Slider':'Side by side';
    el('divider').disabled=split;
};
el('divider').oninput();show(0);
</script></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before', type=Path)
    parser.add_argument('after', type=Path)
    parser.add_argument('--area', choices=['campaign', 'regional', 'all'], default='all')
    parser.add_argument('--mode', choices=['views', 'timing'], default='views')
    parser.add_argument('--html', type=Path)
    args = parser.parse_args()
    if args.html and (args.mode != 'views' or args.html.suffix != '.html'):
        parser.error('Use --html FILE.html with view comparisons only')
    gallery = (args.html, []) if args.html else None
    areas = ['campaign', 'regional'] if args.area == 'all' else [args.area]
    result = {area: compare([run / area / args.mode for run in (args.before, args.after)], area, args.mode, gallery)
              for area in areas}
    if gallery:
        payload = json.dumps(gallery[1]).replace('<', r'\u003c')
        args.html.write_text(HTML.replace('__PAIRS__', payload), encoding='utf-8')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
