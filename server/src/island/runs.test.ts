import { test } from 'node:test';
import assert from 'node:assert/strict';
import { MongoClient } from 'mongodb';
import { randomBytes } from 'node:crypto';
import { checkWatch, layout, runs } from './runs.ts';
import { testWallet } from '../seals/testWallet.ts';

const id = () => randomBytes(32).toString('hex');
const uri = process.env.BEARRICADE_TEST_MONGO_URI;

test('SOL and defended area determine the required waves', () => {
  assert.deepEqual(layout('river',0,0,'calm'),[2,3,3,3,3]);
  assert.deepEqual(layout('river',0,0,'red'),[2,3,4,4,4]);
  assert.deepEqual(layout('river',0,0,'thaw'),[2,3,3,2,2]);
  assert.deepEqual(layout('pine',0,2,'storm'),[5,7,8]);
  assert.throws(()=>layout('unknown',0,0,'red'));
  assert.throws(()=>layout('river',3,0,'calm'));
  assert.throws(()=>layout('ridge',1,-1,'offline'));
});

function events(parcel:string,leg:number) {
  const count=layout(parcel,leg,0,'calm').reduce((a,b)=>a+b,0);
  const kills=Array.from({length:count},(_,i)=>(i+2)*2500);
  return {run:id(),kills,steps:[4500,8500,12000,17000],hp:60,end:kills.at(-1)!+1400};
}

test('A watch needs a checkpoint, rescue, complete waves and plausible elapsed time',()=>{
  const part=events('river',0);
  const row={_id:'a',parcel:'river',leg:0,waves:layout('river',0,0,'calm'),start:10000,
    checkpoint:18000,first:7500,removeAfter:new Date()};
  checkWatch(row,part,55000);
  for (const change of [{kills:part.kills.slice(1)},{steps:[]},{steps:[4000,8000,9000,36000]},
    {steps:[100,800,400,2000]},{end:60000},{hp:0},{hp:101}]) {
    assert.throws(()=>checkWatch(row,{...part,...change},55000));
  }
  assert.throws(()=>checkWatch({...row,checkpoint:undefined},part,55000));
});

test('A successful crossing, winch and gate bind to just one wallet, even on a concurrent claim',
  {skip:!uri},async()=>{
    const dbClient=await MongoClient.connect(uri!);
    const db=dbClient.db('bearicado_runs_'+id().slice(0,14));
    try {
      let now=Date.now();
      const book=runs(db,()=>now);
      const a=testWallet().address;
      const b=testWallet().address;
      const parts=[0,1,2].map(n=>events('river',n));
      await assert.rejects(book.requireWin(a,'river'));
      await assert.rejects(book.qualify(a,'river',parts));
      for (const [leg,part] of parts.entries()) {
        const run=part.run;
        await book.start({run,parcel:'river',leg,weather:'calm',pressure:0});
        const first=part.kills[layout('river',leg,0,'calm')[0]-1];
        await assert.rejects(book.checkpoint({run,first}));
        now+=first;
        await book.checkpoint({run,first});
        now+=part.end-first;
      }
      await assert.rejects(book.qualify(a,'river',[parts[0],parts[0],parts[2]]));
      await assert.rejects(book.qualify(a,'ridge',parts));
      const attempts=await Promise.allSettled([a,b].map(owner=>book.qualify(owner,'river',parts)));
      assert.equal(attempts.filter(x=>x.status==='fulfilled').length,1);
      const [winner,other]=attempts[0].status==='fulfilled'?[a,b]:[b,a];
      await book.requireWin(winner,'river');
      await book.qualify(winner,'river',[]);
      await assert.rejects(book.requireWin(other,'river'));
      await assert.rejects(book.requireWin(winner,'pass'));
    } finally {
      await db.dropDatabase();
      await dbClient.close();
    }
  });
