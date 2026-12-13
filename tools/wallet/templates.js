// Generate fixed, offline transaction layouts from the actual Mac SPL instructions.
// The Android client substitutes only its wallet, derived addresses, rent and blockhash.
import { readFileSync, writeFileSync } from 'node:fs'
import { Keypair, PublicKey } from '@solana/web3.js'
import { identify, prepare, ISSUER } from './parcel.js'
import assert from 'node:assert/strict'

const world = new URL('../../game/world/', import.meta.url)
export const plots = Object.assign({}, ...['territories', 'winter_routes'].map(name =>
  JSON.parse(readFileSync(new URL(name+'.json', world)))))
const placeholder = n => new PublicKey(Uint8Array.from({length:32},(_,i)=>i+n))
const amount = Buffer.alloc(8)
amount.writeBigUInt64LE(0x12345678n)
export async function layouts(issuer = ISSUER) {
  assert.ok(PublicKey.isOnCurve(issuer))
  const result = {}
  for (const [id,plot] of Object.entries(plots)) {
    const deed = await identify(Keypair.fromSeed(placeholder(1).toBytes()).publicKey, {id,name:plot.name,area:plot.bounds[2]*plot.bounds[3]}, issuer)
    const hash = placeholder(90)
    const sizes = []
    const {transaction} = await prepare({
      getMinimumBalanceForRentExemption: bytes => { sizes.push(bytes);return amount.readUInt32LE() },
      getLatestBlockhash: () => ({blockhash:hash.toString(),lastValidBlockHeight:1}),
      getFeeForMessage: () => ({value:10000})
    },deed)
    const bytes = transaction.serialize({requireAllSignatures:false})
    assert.equal(bytes[0], 2)
    assert.equal(transaction.signatures[0].publicKey.toString(), deed.owner.toString())
    assert.equal(transaction.signatures[1].publicKey.toString(), issuer)
    assert.ok(bytes.length <= 1232)
    const offsets = {}
    for (const [field,b] of Object.entries({owner:deed.owner.toBuffer(),mint:deed.mint.toBuffer(),
        seed:Buffer.from(deed.seed),account:deed.account.toBuffer(),block:hash.toBuffer(),rent:amount})) {
      const list = []
      for (let pos = bytes.indexOf(b); pos >= 0; pos = bytes.indexOf(b,pos+b.length)) {
        list.push(pos)
        bytes.fill(0,pos,pos+b.length)
      }
      assert.ok(list.length)
      offsets[field] = list
    }
    result[id] = {issuer,sizes,offsets,wire:bytes.toString('base64')}
  }
  return result
}
if (process.argv[1]?.endsWith('/templates.js')) {
  writeFileSync(new URL('deeds.json',world),JSON.stringify(await layouts(),null,2)+'\n')
}
