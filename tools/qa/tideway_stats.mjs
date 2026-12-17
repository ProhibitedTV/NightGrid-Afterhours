// Node 18+, no packages. Pass Trace or Compare output folders.
// Each timing vector is [count, p50, p95, p99, maximum, >16.67, >33.3, >50].
// Times in the report are milliseconds. Raw trace fields explicitly mark us/ms.
import {readFileSync,existsSync,readdirSync} from 'node:fs';
import {join} from 'node:path';
const read = path => readFileSync(path,'utf8').trim();
function csv(path) {
  // Native recorder and QA export contain only finite numbers.
  const [head,...lines] = read(path).split(/\r?\n/);
  const keys = head.split(',');
  return lines.map(line=>{
    const values=line.split(',');
    if(values.length!==keys.length || values.some(s=>!s || !Number.isFinite(+s))) throw Error(path);
    return Object.fromEntries(keys.map((k,i)=>[k,+values[i]]));
  });
}
const pct = (a,q=.95)=> a.slice().sort((a,b)=>a-b)[Math.ceil(q*a.length)-1];
const round = v=>Number(v.toFixed(3));
function stats(a) {
  if(!a.length) throw Error("empty sample");
  return [a.length,...[.5,.95,.99,1].map(q=>round(pct(a,q))),...[16.67,33.3,50].map(b=>a.filter(t=>t>b).length)];
}
function section(rows){
  const timings = ['world_us','physics_us','build_us','pre_post_us','cpu_ms','gpu_ms','visible','shadow'];
  return {wall:stats(rows.map(r=>r.wall_us/1000)),
    p95:Object.fromEntries(timings.map(k=>[k.replace(/_us$/, "_ms"),round(pct(rows.map(r=>r[k]))/(k.endsWith('_us')?1000:1))]))};
}
function report(path){
  const m=JSON.parse(read(join(path,'scope.json')));
  const f8=csv(join(path,'drive.csv'));
  if (m.flags.includes('--drive-photos') || !m.flags.includes('--tideway-trace')) throw Error(path);
  const rows=csv(join(path,'pacing.csv'));
  // Require both post-draw endpoints to be in the drive window.
  const drive=rows.filter(r=>r.t_us-r.wall_us>=m.input_us && r.t_us<=m.end_us && r.wall_us>0);
  if(m.physics_hz!==60 || m.size!=='(1920, 1080)' || m.renderer!=='forward_plus' || m.driver!=='vulkan'
      || m.seed!==834726 || drive.length<300 || f8.at(-1).world_z < -240 || Math.abs(f8.at(-1).world_x+60)>1) throw Error(path);
  let lag=Infinity;
  const hitches=[0,0,0];
  for (const r of drive) {
    lag = r.stages ? 0 : lag+1;
    if (r.wall_us>33300) hitches[lag===0?0:lag<=8?1:2]++;
  }
  const pipes=['draw_pipes','mesh_pipes','surface_pipes','specializations'];
  const worst = drive.reduce((a,b)=>a.wall_us>b.wall_us?a:b);
  const warehouse=m.events.filter(e=>e.category==='crane_gear_measure');
  const stage=m.events.filter(e=>e.category==='chunk_stage' && e.detail.block.join(',')==='-4,-2' && e.detail.phase===2);
  return {path,flags:m.flags,ms:{initToInput:round(m.init_to_input_ms),stagingToInput:round(m.stage_to_input_ms),
      stageThroughFocus:round((m.focused_us-m.stage_us)*.001),firstPostFromStage:round((rows[0].t_us-m.stage_us)*.001),
      firstPrePost:rows[0].pre_post_us/1000,route:round(m.route_ms),
      warehouse:warehouse.map(e=>e.duration_us/1000),stage:stage.map(e=>e.duration_us/1000)},
    f8:stats(f8.map(r=>r.frame_ms)), all:section(drive),
    north:section(drive.filter(r=>r.z < -245 && r.z > -310 && r.x > -10)),
    south:section(drive.filter(r=>r.z < -245 && r.z > -310 && r.x < -48)),
    unfocused:drive.filter(r=>!r.focused).length, pipelineDelta:pipes.map(k=>drive.at(-1)[k]-drive[0][k]),
    hitchesByStageLag:hitches, peak:[worst.frame,worst.x,worst.z,worst.wall_us,worst.build_us,worst.pre_post_us],
    buildPeakMs:Math.max(...drive.map(r=>r.build_us))/1000};
}
for (const root of process.argv.slice(2)){
  for (const name of readdirSync(root).sort()){
    const path=join(root,name);
    if (existsSync(join(path,'scope.json'))) console.log(JSON.stringify(report(path)));
  }
}
