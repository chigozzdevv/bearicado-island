import { Transaction } from '@solana/web3.js'
import { readFileSync } from 'node:fs'
const layouts = JSON.parse(readFileSync(new URL('../../game/world/deeds.json',import.meta.url)))
export function fillTemplate(plan,deed,id) {
  const {wire,offsets} = layouts[id]
  const rent = Buffer.alloc(8)
  rent.writeBigUInt64LE(BigInt(plan.rent))
  const values = {owner:deed.owner.toBuffer(),mint:deed.mint.toBuffer(),account:Buffer.from(plan.account,'base64'),
    block:Buffer.from(plan.block,'base64'),rent}
  const bytes = Buffer.from(wire,'base64')
  for (const [key,places] of Object.entries(offsets)) for (const pos of places) values[key].copy(bytes,pos)
  return Transaction.from(bytes)
}
