// Node 18+. Accept one or more folders containing scope.json and pacing.csv.
import {readFileSync} from 'node:fs';
import {join} from 'node:path';

for (const path of process.argv.slice(2)) {
  const read = file => readFileSync(join(path,file),'utf8').trim();
  const meta = JSON.parse(read('scope.json'));
  const [keys,...lines] = read('pacing.csv').split(/\r?\n/).map(line=>line.split(','));
  const frames = lines.map(line=>{
    if (line.length!==keys.length || line.some(v=>!v || !Number.isFinite(+v))) throw Error(path);
    return Object.fromEntries(keys.map((k,i)=>[k,+line[i]]));
  }).filter(r=>r.wall_us>0 && r.t_us-r.wall_us>=meta.input_us && r.t_us<=meta.end_us);
  if (!frames.length || meta.seed!==834726 || meta.physics_hz!==60 || meta.size!=='(1920, 1080)' ||
      meta.renderer!=='forward_plus' || meta.driver!=='vulkan') throw Error(path);
  const vector = key => {
    const sorted = frames.map(r=>r[key]).sort((a,b)=>a-b);
    const scale = key.endsWith('_us') ? .001 : 1;
    return [.5,.95,.99,1].map(q=>+(scale*sorted[Math.ceil(sorted.length*q)-1]).toFixed(3));
  };
  const peak = frames.reduce((a,b)=>a.wall_us>b.wall_us?a:b);
  console.log(JSON.stringify({
    path, frames:frames.length, unfocused:frames.filter(r=>!r.focused).length,
    route_ms:meta.route_ms, init_to_input_ms:meta.init_to_input_ms,
    wall_ms:vector('wall_us'), above_16_67_33_3_50:[16670,33300,50000].map(t=>frames.filter(r=>r.wall_us>t).length),
    cpu_ms:vector('cpu_ms'), gpu_ms:vector('gpu_ms'), world_ms:vector('world_us'),
    physics_ms:vector('physics_us'), build_ms:vector('build_us'), pre_post_ms:vector('pre_post_us'),
    visible:vector('visible'), shadow:vector('shadow'), peak,
    pipeline_delta:['draw_pipes','mesh_pipes','surface_pipes','specializations'].map(k=>frames.at(-1)[k]-frames[0][k])
  }));
}
