import { runs } from './runs.ts';
import { ledger } from './chain.ts';
import { randomBytes, randomUUID } from 'node:crypto';
import { address, createSolanaRpc } from '@solana/kit';
import { hasSeekerGenesisToken } from '@solana-mobile/skr-genesis-token';
import type { Db } from 'mongodb';
import { HttpError } from '../errors.ts';
import { publicKeyBytes, verifySignature } from '../seals/verify.ts';
import { plots } from '../territory/catalog.ts';

export async function seeker(owner: string): Promise<boolean | null> {
  try {
    const endpoint = process.env.SOLANA_MAINNET_RPC || 'https://api.mainnet-beta.solana.com';
    if (new URL(endpoint).protocol !== 'https:') return null;
    const rpc = createSolanaRpc(endpoint);
    return await hasSeekerGenesisToken(rpc, address(owner), {
      commitment: 'finalized', abortSignal: AbortSignal.timeout(3000),
    });
  } catch {
    // RPC outages cannot grant cosmetics or prevent a valid signature from being saved.
    return null;
  }
}

export function challengeFor(playerId: string, parcel: string, origin: string, now: number) {
  const url = new URL(origin);
  if (url.protocol !== 'https:' || url.username || url.password || url.origin !== origin) {
    throw new Error('Invalid wallet origin');
  }
  if (!publicKeyBytes(playerId) || parcel!=='') throw new HttpError(400, 'Unknown wallet or territory.');
  const expiresAt = now + 120_000;
  const nonce = randomBytes(20).toString('hex');
  const area = 0;
  const statement = 'Restore my Bearicado Island records.';
  const message = [url.host + ' wants you to sign in with your Solana account:', playerId, '',
    statement + ' Check Seeker cosmetics. No funds move.', '', 'URI: ' + origin, 'Version: 1',
    'Chain ID: solana:mainnet', 'Nonce: ' + nonce, 'Issued At: ' + new Date(now).toISOString(),
    'Expiration Time: ' + new Date(expiresAt).toISOString()].join('\n');
  return { _id: String(randomUUID()), playerId, parcel, area, message, expiresAt, removeAfter: new Date(expiresAt) };
}
type Challenge = ReturnType<typeof challengeFor>;
type Proof = Pick<Challenge, 'playerId' | 'message' | 'parcel' | 'area'> &
  { _id: string; id: string; signature: string; acceptedAt: string };

// The server indexes finalized deeds for the chart. The index is never an
// ownership authority. A new game session always re-reads Solana after sign-in.
export function identity(db: Db, origin: string, lookup = seeker, chain = ledger()) {
  const progress = runs(db);
  const nonces = db.collection<Challenge>('island_nonces');
  const deeds = db.collection<Proof>('island_deeds');
  const chart = db.collection<{_id:string;slot:number;area:number;parcels:number}>('island_chart');
  const sessions = new Map<string,{owner:string;expires:number}>();
  const now = () => Date.now();
  function session(input:Record<string,unknown>) {
    const record = typeof input.session==='string' ? sessions.get(input.session) : null;
    if (!record || now() >= record.expires) throw new HttpError(401,'Link wallet again.');
    return record;
  }
  async function holdings(owner:string) {
    const {claims,slot} = await chain.read(owner);
    const area = claims.reduce((sum,land)=>sum+land.area,0);
    // A slow RPC must never replace a more recent observation.
    if (area>0) await chart.updateOne({_id:owner},{$setOnInsert:{slot,area,parcels:claims.length}},{upsert:true});
    await chart.updateOne({_id:owner,slot:{$lte:slot}},{$set:{slot,area,parcels:claims.length}});
    const rows = await db.collection<{_id:string;playerId:string;rewardFinish:string}>('daily_actions').find({playerId:owner,_id:{$regex:'^reward:'}},
      {projection:{rewardFinish:1}}).toArray();
    return {playerId:owner,chain:'devnet',claims,slot,finishes:rows.map(x=>x.rewardFinish).filter(Boolean)};
  }
  return {
    async issue(input: Record<string, unknown>) {
      if (typeof input.playerId !== 'string' || input.parcel !== '') {
        throw new HttpError(400,'Update Bearicado to claim on Solana Devnet.');
      }
      const challenge = challengeFor(input.playerId,'',origin,now());
      await nonces.insertOne(challenge);
      return { challengeId: challenge._id, message: challenge.message };
    },
    async accept(input: Record<string, unknown>) {
      const { challengeId, signature } = input;
      if (typeof challengeId !== 'string' || typeof signature !== 'string') throw new HttpError(400, 'Invalid proof.');
      const nonce = await nonces.findOne({ _id: challengeId });
      if (!nonce || nonce.parcel || nonce.expiresAt <= now() || !verifySignature(nonce, signature)) throw new HttpError(401, 'Sign again.');
      const removed = await nonces.deleteOne({ _id: challengeId, expiresAt: { $gt: now() } });
      if (!removed.deletedCount) throw new HttpError(409,'Sign again.');
      const owner = nonce.playerId;
      const [holder,world] = await Promise.all([lookup(owner),holdings(owner)]);
      const token = randomBytes(32).toString('hex');
      for (const [k,v] of sessions) if (v.expires<=now()) sessions.delete(k);
      if (sessions.size>=10000) sessions.delete(sessions.keys().next().value!);
      sessions.set(token,{owner,expires:now()+6*3600_000});
      return {...world,session:token,seeker:holder};
    },
    start: progress.start,
    checkpoint: progress.checkpoint,
    async qualify(input:Record<string,unknown>) {
      const {owner} = session(input);
      if (typeof input.parcel!=='string') throw new HttpError(400,'Unknown plot.');
      return progress.qualify(owner,input.parcel,input.parts);
    },
    async plan(input:Record<string,unknown>) {
      const {owner} = session(input);
      const parcel = input.parcel;
      if (typeof parcel!=='string' || !plots.has(parcel)) throw new HttpError(400,'Unknown plot.');
      const parent = plots.get(parcel)!.parent;
      const world = await chain.read(owner,true);
      if (parent && !world.claims.some(x=>x.parcel===parent)) throw new HttpError(409,'Claim the connecting territory first.');
      if (world.claims.some(x=>x.parcel===parcel)) return {existing:true,owner};
      await progress.requireWin(owner,parcel);
      return chain.plan(owner,parcel,world.balance);
    },
    async sync(input:Record<string,unknown>) {
      const record = session(input);
      const world = await holdings(record.owner);
      return world;
    },
    async standings() {
      const rows=await chart.find({area:{$gt:0}}).sort({area:-1,_id:1}).limit(20).toArray();
      return {entries:rows.map(row=>({player:row._id.slice(0,4)+'…'+row._id.slice(-4),area:row.area,parcels:row.parcels}))};
    },
    // Receipts from the old release remain readable as historical signatures only.
    async read(id: string) {
      const proof = await deeds.findOne({ id });
      if (!proof || !verifySignature(proof, proof.signature)) throw new HttpError(404, 'Proof unavailable.');
      const { _id, ...publicFields } = proof;
      return {...publicFields,legacy:true};
    },
  };
}
