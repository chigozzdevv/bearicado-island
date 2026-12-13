import { createHash, createPrivateKey, createPublicKey, sign, type KeyObject } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { publicKeyBytes } from '../seals/verify.ts';
import { HttpError } from '../errors.ts';

export type Layout = {
  issuer:string;
  sizes:number[];
  offsets:Record<string,number[]>;
  wire:string;
};
export const templates:Record<string,Layout> = JSON.parse(readFileSync(new URL('../../../game/world/deeds.json',import.meta.url),'utf8'));

export function seedFor(owner:string,parcel:string) {
  return createHash('sha256').update('bearicado-v2-'+parcel+':').update(publicKeyBytes(owner)!).digest('hex').slice(0,32);
}

export function signingKey() {
  const path = process.env.ISLAND_ISSUER;
  if (!path) throw new HttpError(503,'Claim issuer offline.');
  return createPrivateKey(readFileSync(path));
}

// Only fill the fixed SPL template shipped with the server. Neither the
// client nor the RPC can provide a transaction or choose the program.
export function endorse(layout:Layout, key:KeyObject, owner:string, parcel:string, mint:string, account:string, block:string, rent:number) {
  const issuer = publicKeyBytes(layout.issuer);
  const pub = createPublicKey(key).export({format:'der',type:'spki'}).subarray(-32);
  if (!issuer || !pub.equals(issuer) || key.asymmetricKeyType!=='ed25519') throw new HttpError(503,'Claim issuer unavailable.');
  if (!Number.isSafeInteger(rent) || rent<1 || rent>10_000_000) throw new HttpError(503,'Check Devnet rent.');
  const packet = Buffer.from(layout.wire,'base64');
  const bytes = Buffer.alloc(8);
  bytes.writeBigUInt64LE(BigInt(rent));
  const fields={owner:publicKeyBytes(owner),mint:publicKeyBytes(mint),account:publicKeyBytes(account),
    block:publicKeyBytes(block),rent:bytes,seed:Buffer.from(seedFor(owner,parcel))};
  for (const [field,data] of Object.entries(fields)) {
    if (!data || !layout.offsets[field]?.length) throw new HttpError(503,'Invalid claim layout.');
    for (const offset of layout.offsets[field]) data.copy(packet,offset);
  }
  const message=packet.subarray(129);
  if (packet.length>1232 || packet[0]!==2 || message[0]!==2 ||
      !message.subarray(4,36).equals(fields.owner!) || !message.subarray(36,68).equals(issuer)) {
    throw new HttpError(503,'Invalid deed signers.');
  }
  return sign(null,message,key).toString('base64');
}
