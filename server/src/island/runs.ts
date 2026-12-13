import { createHash } from 'node:crypto';
import type { Db } from 'mongodb';
import { HttpError } from '../errors.ts';
import { plots } from '../territory/catalog.ts';

const routes: Record<string, number[][]> = {
  river: [[2,3,3,3,3], [2,3,3,4], [3,4,5,5]],
  ridge: [[3,4,4], [3,3,4,4], [3,4,3,3]],
  harbour: [[2,3,3,4]], pass: [[3,3,4,4]], pine: [[2,3,4]],
  cove: [[2,2,3,3]], flats: [[2,3,3,4]], wharf: [[2,3,4,3]],
};
const shift: Record<string,number> = {calm:0, offline:0, thaw:-2, frost:1, red:3, storm:5};
type Watch = {
  _id:string; parcel:string; leg:number; waves:number[]; start:number;
  checkpoint?:number; first?:number; owner?:string; removeAfter:Date;
};
type Permit = {_id:string; owner:string; parcel:string; runs:string[]; verified:Date};

function runId(value:unknown) {
  if (typeof value !== 'string' || !/^[0-9a-f]{64}$/.test(value)) throw new HttpError(400,'Missing watch record.');
  return createHash('sha256').update(value).digest('hex');
}

export function layout(parcel:string, leg:number, pressure:number, weather:string):number[] {
  const base = plots.has(parcel) && Number.isInteger(leg) && routes[parcel]?.[leg];
  if (!base || !Number.isInteger(pressure) || pressure<0 || pressure>3 ||
      typeof weather !== 'string' || !Object.hasOwn(shift,weather)) throw new HttpError(400,'Unknown watch.');
  const waves = base.map(n=>Math.min(8,n+pressure));
  let delta = shift[weather];
  while (delta) {
    const before = delta;
    for (let i=waves.length-1;i>=0 && delta;i--) {
      const n = waves[i]+Math.sign(delta);
      if (n>8 || n<Math.max(2,pressure+1)) continue;
      waves[i]=n;
      delta -= Math.sign(delta);
    }
    if (delta===before) break;
  }
  return waves;
}

function mismatch():never { throw new HttpError(409,'Incomplete watch. Replay the route online.'); }

// Event times are simulation milliseconds. Pauses can lengthen real time,
// but a client cannot compress a whole watch into a claim request.
export function checkWatch(watch:Watch, raw:unknown, until:number) {
  if (!raw || typeof raw!=='object' || !watch.checkpoint || !watch.first) mismatch();
  const {kills,steps,end,hp} = raw as Record<string,any>;
  const {parcel,leg,waves,start,first,checkpoint}=watch;
  if (!Array.isArray(kills) || !Array.isArray(steps) || steps.length>32 ||
      !Number.isSafeInteger(hp) || hp<1 || hp>100 ||
      !Number.isSafeInteger(end) || end<10000 || end>until-start+5000 ||
      checkpoint>=until || kills.length!==waves.reduce((a,b)=>a+b,0) || kills[waves[0]-1]!==first) mismatch();
  for (const series of [kills,steps]) {
    let last=0;
    for (const t of series) {
      if (!Number.isSafeInteger(t) || t<last || t>end) mismatch();
      last=t;
    }
  }
  const crossing=parcel==='river' && leg===0;
  const needed = parcel==='river' ? [4,2,0][leg] : parcel==='ridge' ? [3,7,0][leg] : 2;
  if (steps.length<needed || (crossing && (steps[0]>50100 || steps[3]-steps[0]<4000))) mismatch();
  let stopped=0;
  for (const [i,count] of waves.entries()) {
    if (i===0 ? kills[0]<800 : kills[stopped]-kills[stopped-1]<1000) mismatch();
    if (crossing && i>0 && kills[stopped]<steps[i-1]) mismatch();
    stopped+=count;
  }
}

export function runs(db:Db, time = Date.now) {
  const watches=db.collection<Watch>('island_watches');
  const permits=db.collection<Permit>('island_permits');
  return {
    async start(input:Record<string,unknown>) {
      const {parcel,leg,weather,pressure}=input;
      if (typeof parcel!=='string' || typeof leg!=='number' || typeof weather!=='string' ||
          typeof pressure!=='number') throw new HttpError(400,'Invalid watch.');
      const _id=runId(input.run);
      const waves=layout(parcel,leg,pressure,weather);
      const start=time();
      await watches.updateOne({_id},{$setOnInsert:{parcel,leg,waves,start,removeAfter:new Date(start+30*86400000)}},{upsert:true});
      return {registered:true};
    },
    async checkpoint(input:Record<string,unknown>) {
      const _id=runId(input.run);
      const now=time();
      const first=input.first;
      if (typeof first!=='number' || !Number.isSafeInteger(first) || first<800) mismatch();
      const saved=await watches.updateOne({_id,start:{$lte:now-first+5000},first:{$exists:false}},{$set:{first,checkpoint:now}});
      if (!saved.matchedCount && !await watches.findOne({_id,first})) mismatch();
      return {registered:true};
    },
    async qualify(owner:string,parcel:string,parts:unknown) {
      if (!plots.has(parcel)) mismatch();
      const _id=owner+':'+parcel;
      if (await permits.findOne({_id})) return {verified:true};
      if (!Array.isArray(parts) || parts.length!==routes[parcel].length) mismatch();
      const ids=parts.map(p=>runId(p?.run));
      const now=time();
      await db.client.withSession(session=>session.withTransaction(async()=>{
        const rows=await watches.find({_id:{$in:ids}},{session}).toArray();
        const ordered=ids.map(id=>rows.find(w=>w._id===id));
        for (const [i,w] of ordered.entries()) {
          if (!w || w.leg!==i || w.parcel!==parcel || +w.removeAfter<=now || (w.owner && w.owner!==owner)) mismatch();
          checkWatch(w,parts[i],ordered[i+1]?.start ?? now);
        }
        await watches.updateMany({_id:{$in:ids}},{$set:{owner}},{session});
        await permits.updateOne({_id},{$setOnInsert:{owner,parcel,runs:ids,verified:new Date(now)}},{session,upsert:true});
      }));
      return {verified:true};
    },
    async requireWin(owner:string,parcel:string) {
      if (!await permits.findOne({_id:owner+':'+parcel})) throw new HttpError(409,'Finish this route to claim it.');
    },
  };
}
