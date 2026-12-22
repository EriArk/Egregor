// SPDX-License-Identifier: GPL-3.0-or-later
// Run beside the pinned procedural-animals package.json. Stdout is NDJSON.
// No renderer, browser, textures, time stamps or user-specific paths.
import {buildAnimalData} from './src/build.js';
import {loadSpecies} from './src/registry.js';
import {Animal} from './src/animal.js';

const plans = {
  fox:    {speed: .82,  size: 1.62},
  spider: {speed: .093, size:  .94},
  snake:  {speed: .23,  size: 1.87},
  fish:   {speed: .32,  size: 1.04},
  crow:   {speed: .48,  size:  .94},
};
const floats = a => Buffer.from(a.buffer, a.byteOffset, a.byteLength).toString('base64');
const matrix = m => m.toArray().map(v => +v.toFixed(7));

// Fit the seam to a recurring pose once the animal settles into its stride.
// Both the position and orientation of each bone contribute to the match.
function clip(sp, data, speed, length, feeding=false) {
  const animal = new Animal(sp, data, {quality:'crowd',ground:()=>0});
  const sk = animal.render.skeleton, frames = [], travel = [];
  for (let step=0; step<300; step++) {
    if(feeding && step===90) animal.play('eat');
    animal.move({speed,heading:0});
    animal.update(1/60);
    if (step<89 || step%2===0) continue;
    const {x,y,z}=animal.position;
    const pose=sk.bones.map(b=>{
      const m=matrix(b.matrixWorld);
      m[12]-=x; m[14]-=z;
      if(sp.plan==='swimmer') m[13]-=y;
      if(!m.every(Number.isFinite)) throw Error(sp.id+' invalid transform');
      return m;
    });
    frames.push(pose);
    travel.push(z);
  }
  let start=0,end=60,min=Infinity;
  if (speed) {
    for(let s=0;s<22;s++) for(let e=s+11;e<Math.min(frames.length-1,s+80);e++) {
      let diff=0;
      for(let b=0;b<sk.bones.length;b++) for(let c=0;c<15;c++) {
        const delta=frames[s][b][c]-frames[e][b][c];
        const derivative=frames[s+1][b][c]-frames[e+1][b][c]-delta;
        diff+=(delta*delta+derivative*derivative)*(c<12?.008:1/(length*length));
      }
      if(diff<min) { start=s;end=e;min=diff; }
    }
  }
  const stride=(travel[end]-travel[start])*30/(end-start);
  const rest=sk.bind.map(matrix);
  const cycle=frames.slice(start,end).filter((_,i)=>speed || i%4===0);
  animal.dispose();
  return {rest, stride, duration:(end-start)/30, frames:cycle};
}

for (const id of (process.argv.length>2 ? process.argv.slice(2) : Object.keys(plans))) {
  const plan=plans[id],sp=await loadSpecies(id);
  const d=await buildAnimalData(sp,{worker:false,seed:349,quality:'crowd'});
  const bounds=[0,1,2].map(axis=>{
    const xyz=d.pos.filter((_,i)=>i%3===axis);
    return [Math.min(...xyz),Math.max(...xyz)];
  });
  const length=Math.max(...bounds.map(([lo,hi])=>hi-lo));
  const drift=clip(sp,d,plan.speed,length), idle=clip(sp,d,0,length);
  const clips={rest:{...idle,rest:undefined},move:{...drift,rest:undefined}};
  if(id==='fox'||id==='crow') clips.feed={...clip(sp,d,0,length,true),rest:undefined};
  const packed={};
  for(const field of ['pos','nrm','index','tint','skinIndex','skinWeight']) packed[field]=floats(d[field]);
  const eyes=d.eyes.map(e=>({c:e.c,r:e.spec.r*(e.scale||1),bone:d.bones.findIndex(b=>b.name===e.bone)}));
  console.error(id,d.nV,'bounds',JSON.stringify(bounds.map(pair=>pair.map(x=>+x.toFixed(3)))),'speed',drift.stride.toFixed(3),'cycle',drift.frames.length,'eyes',eyes.length);
  console.log(JSON.stringify({id,...packed, bones:d.bones.map(b=>b.name), eyes,scale:plan.size/length,
    rest:idle.rest, clips}));
}
