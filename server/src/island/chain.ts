import { setTimeout as wait } from 'node:timers/promises';
import { endorse, seedFor, signingKey, templates } from './issuer.ts';
import { address, createAddressWithSeed, getAddressEncoder, getProgramDerivedAddress } from '@solana/kit';
import { areaOf, plots } from '../territory/catalog.ts';
import { HttpError } from '../errors.ts';

const token = address('TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb');
const associated = address('ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL');
const DEVNET = 'EtWTRABZaYq6iMfeYKouRu166VU2xqa1wcaWoxPkrZBG';
const encode = getAddressEncoder();
export type Land = {parcel:string; area:number; mint:string; account:string};

export async function addresses(owner:string, parcel:string, issuer=templates[parcel].issuer):Promise<Land> {
  const baseAddress = address(owner);
  const mint = await createAddressWithSeed({baseAddress:address(issuer),programAddress:token,seed:seedFor(owner,parcel)});
  const [account] = await getProgramDerivedAddress({programAddress:associated,
    seeds:[encode.encode(baseAddress),encode.encode(token),encode.encode(mint)]});
  return {parcel,area:areaOf(parcel),mint,account};
}

type Account = {lamports?:number;owner:string; data:{parsed?:{type?:string; info?:Record<string,any>}}};
export function valid(owner:string, land:Land, mint:Account|null, account:Account|null):boolean {
  if (mint?.owner !== token || account?.owner !== token ||
      mint.data.parsed?.type !== 'mint' || account.data.parsed?.type !== 'account') return false;
  const m = mint.data.parsed.info;
  const a = account.data.parsed.info;
  if (!m || !a || !m.isInitialized || m.decimals !== 0 || m.mintAuthority !== null || m.freezeAuthority !== null ||
      m.supply !== '1' || a.mint !== land.mint || a.owner !== owner || a.state !== 'initialized' ||
      a.tokenAmount?.amount !== '1' || !Array.isArray(m.extensions)) return false;
  const ext = (id:string) => m.extensions.find((x:{extension:string})=>x.extension===id);
  const data = ext('tokenMetadata')?.state;
  const name = 'Bearicado · '+plots.get(land.parcel)!.name+' · '+land.area+' m²';
  return !!ext('nonTransferable') && ext('metadataPointer')?.state?.metadataAddress===land.mint &&
    data?.name===name && data.symbol==='BEARLAND' && data.mint===land.mint && !data.updateAuthority;
}

// The two clients use the same seeds and immutable Token-2022 metadata. Only
// finalized accounts count. Neither an HTTP receipt nor a client-reported area does.
export function ledger(url = process.env.SOLANA_DEVNET_RPC || 'https://api.devnet.solana.com', layouts=templates, key=signingKey) {
  if (new URL(url).protocol !== 'https:' && !url.startsWith('http://127.0.0.1:')) throw new Error('Bad Devnet endpoint');
  // Space public-node reads so a phone opening the signing sheet never starts
  // four new connections at once. Never use cached deeds for authentication.
  let nextRead = 0;
  const rents = new Map<number,{price:number;until:number}>();
  async function rpc<T>(method:string,params:unknown[]):Promise<T> {
    // The public endpoint can explicitly ask for a ten-second backoff.
    const deadline = Date.now()+12100;
    for (let attempt=0;attempt<3;attempt++) {
      if (url==='https://api.devnet.solana.com') {
        const now = Date.now();
        const start=Math.max(now,nextRead);
        if (start>deadline-500) break;
        nextRead=start+290;
        if (start>now) await wait(start-now);
      }
      const time = deadline-Date.now();
      if (time<150) break;
      try {
        const response = await fetch(url,{method:'POST',redirect:'error',signal:AbortSignal.timeout(Math.min(time,4500)),
          headers:{'content-type':'application/json'},body:JSON.stringify({jsonrpc:'2.0',id:1,method,params})});
        if (response.ok) {
          const json = await response.json() as {result?:T;error?:{code:number}};
          if (json.result != null) return json.result;
          if (json.error?.code!==429) break;
        } else {
          await response.text();
          if (response.status!==429 && response.status<500) break;
        }
        const pause=Math.max(Number(response.headers.get('retry-after')||0)*1000,900*(attempt+1));
        if (attempt===2 || Date.now()+pause>=deadline) break;
        await wait(pause);
      } catch {
        if (attempt<2) await wait(480);
      }
    }
    throw new HttpError(503,'Devnet is busy. Try again.');
  }
  async function rentFor(size:number) {
    const known=rents.get(size);
    if (known && known.until>Date.now()) return known.price;
    const price=await rpc<number>('getMinimumBalanceForRentExemption',[size]);
    rents.set(size,{price,until:Date.now()+300000});
    return price;
  }
  return {
    async read(owner:string, withBalance=false) {
      const all = await Promise.all([...plots.keys()].map(id=>addresses(owner,id,layouts[id].issuer)));
      const keys=all.flatMap(x=>[x.mint,x.account]);
      if(withBalance) keys.push(owner);
      const {value,context} = await rpc<{context:{slot:number};value:(Account|null)[]}>('getMultipleAccounts',
        [keys,{encoding:'jsonParsed',commitment:'finalized'}]);
      if (value.length!==keys.length || !Number.isSafeInteger(context.slot)) throw new HttpError(503,'Incomplete account data.');
      const claims:Land[]=[];
      for (const [i,land] of all.entries()) {
        const parent = plots.get(land.parcel)!.parent;
        if (parent && !claims.some(x=>x.parcel===parent)) continue;
        if (valid(owner,land,value[2*i],value[2*i+1])) claims.push(land);
      }
      return {claims,slot:context.slot,...(withBalance ? {balance:value.at(-1)?.lamports ?? 0} : {})};
    },
    async plan(owner:string, parcel:string, balance?:number) {
      if (!plots.has(parcel)) throw new HttpError(400,'Unknown land.');
      const layout = layouts[parcel];
      const land = await addresses(owner,parcel,layout.issuer);
      const sizes:number[] = layouts[parcel].sizes;
      const funds=balance ?? (await rpc<{value:number}>('getBalance',[owner,{commitment:'confirmed'}])).value;
      if (!Number.isSafeInteger(funds) || funds<10000) throw new HttpError(409,'Add Devnet test SOL and retry.');
      const rent=await rentFor(sizes[0]);
      const ataRent=await rentFor(sizes[1]);
      if (funds < rent+ataRent+10000) throw new HttpError(409,'Add Devnet test SOL and retry.');
      if (!url.startsWith('http://127.0.0.1:') && await rpc<string>('getGenesisHash',[])!==DEVNET) {
        throw new HttpError(503,'Devnet unavailable.');
      }
      const block=await rpc<{value:{blockhash:string;lastValidBlockHeight:number}}>('getLatestBlockhash',[{commitment:'confirmed'}]);
      const bytes = (key:string)=>Buffer.from(encode.encode(address(key))).toString('base64');
      const {blockhash,lastValidBlockHeight}=block.value;
      const signature=endorse(layout,key(),owner,parcel,land.mint,land.account,blockhash,rent);
      return {parcel,owner,rent,account:bytes(land.account),block:bytes(blockhash),lastValidBlockHeight,signature};
    },
  };
}
