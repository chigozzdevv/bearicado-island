import { Transaction } from '@solana/web3.js'
import layouts from '../../game/world/deeds.json' with { type: 'json' }

// The issuer signs the layout's exact account ordering. Recompiling the same
// instructions can sort the new mint and associated account differently.
export function fillTemplate(plan, deed, id, catalog = layouts) {
  const { wire, offsets, issuer } = catalog[id]
  if (!plan || plan.parcel !== id || plan.owner !== deed.owner.toBase58() ||
      issuer !== deed.base.toBase58() || deed.base.equals(deed.owner)) {
    throw new Error('Reopen this territory with the linked wallet.')
  }
  if (!Number.isSafeInteger(plan.rent) || plan.rent <= 0 || plan.rent > 10000000) {
    throw new Error('Unexpected Devnet rent. Reopen this claim.')
  }
  const signature = Buffer.from(plan.signature, 'base64')
  const block = Buffer.from(plan.block, 'base64')
  if (signature.length !== 64 || !signature.some(Boolean) || block.length !== 32 ||
      !deed.account.toBuffer().equals(Buffer.from(plan.account, 'base64'))) {
    throw new Error('Invalid deed approval. Reopen this claim.')
  }
  const rent = Buffer.alloc(8)
  rent.writeBigUInt64LE(BigInt(plan.rent))
  const values = {owner:deed.owner.toBuffer(), mint:deed.mint.toBuffer(), seed:Buffer.from(deed.seed),
    account:deed.account.toBuffer(), block, rent}
  const bytes = Buffer.from(wire,'base64')
  for (const [key,places] of Object.entries(offsets)) for (const pos of places) values[key].copy(bytes,pos)
  signature.copy(bytes,65)
  const tx = Transaction.from(bytes)
  if (tx.signatures.length !== 2 || !tx.signatures[0].publicKey.equals(deed.owner) ||
      !tx.signatures[1].publicKey.equals(deed.base) || !tx.signatures[1].signature || !tx.verifySignatures(false)) {
    throw new Error('The island signature could not be verified. Reopen this claim.')
  }
  return tx
}

export async function quoteDeed(connection, deed, id, plan, catalog = layouts) {
  const transaction = fillTemplate(plan, deed, id, catalog)
  if (!Number.isSafeInteger(plan.lastValidBlockHeight) || plan.lastValidBlockHeight <= 0) {
    throw new Error('Missing Devnet deadline. Reopen this claim.')
  }
  const [mintSize, accountSize] = catalog[id].sizes
  const [mintRent, tokenRent, fee] = await Promise.all([
    connection.getMinimumBalanceForRentExemption(mintSize),
    connection.getMinimumBalanceForRentExemption(accountSize),
    connection.getFeeForMessage(transaction.compileMessage(), 'confirmed'),
  ])
  if (mintRent !== plan.rent) throw new Error('Devnet rent has changed. Reopen this claim.')
  if (fee.value == null) throw new Error('Approval expired. Reopen the claim in the game.')
  const block = {blockhash:transaction.recentBlockhash, lastValidBlockHeight:plan.lastValidBlockHeight}
  return { transaction, cost: mintRent + tokenRent + fee.value, block }
}
