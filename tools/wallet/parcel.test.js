import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ledger } from '../../server/src/island/chain.ts'
import { fillTemplate } from './wire.js'
import { Connection, Keypair, sendAndConfirmTransaction } from '@solana/web3.js'
import { identify, prepare, verify } from './parcel.js'
import { readFileSync } from 'node:fs'

const catalog = {
  ...JSON.parse(readFileSync(new URL('../../game/world/territories.json', import.meta.url))),
  ...JSON.parse(readFileSync(new URL('../../game/world/winter_routes.json', import.meta.url))),
}
const connection = new Connection('http://127.0.0.1:19899', 'confirmed')

test('one permanent, non-transferable deed per wallet and parcel on a local validator', async () => {
  // At genesis a local validator may still accept a zero-fee blockhash
  // while returning the regular fee estimate. Wait for a finalized slot.
  for (let i = 0; i < 120 && await connection.getSlot('finalized') === 0; i++) {
    await new Promise(resolve => setTimeout(resolve, 500))
  }
  assert.ok(await connection.getSlot('finalized') > 0, 'Local validator never finalized its first slot')
  const player = Keypair.generate()
  const funding = await connection.requestAirdrop(player.publicKey, 100_000_000)
  await connection.confirmTransaction(funding, 'finalized')
  const deeds = []
  const registry = ledger('http://127.0.0.1:19899')
  for (const [id, plot] of Object.entries(catalog)) {
    const parcel = { id, name: plot.name, area: plot.bounds[2] * plot.bounds[3] }
    const deed = await identify(player.publicKey, parcel)
    const before = await connection.getBalance(player.publicKey)
    const { transaction, cost } = await prepare(connection, deed)
    const {balance} = await registry.read(player.publicKey.toString(),true)
    // Finalized reads can still include the cost of a recently confirmed deed.
    assert.ok(balance>=before && balance<=100_000_000)
    const plan = await registry.plan(player.publicKey.toString(),id,balance)
    assert.equal(plan.owner,player.publicKey.toString())
    assert.equal(plan.parcel,id)
    const packet = fillTemplate(plan, deed, id)
    // Exercise the native APK layout on alternate plots. Compare program,
    // account order and data on every instruction on both platforms.
    assert.equal(packet.instructions.length,transaction.instructions.length)
    for (let i=0; i<packet.instructions.length;i++) {
      const a=packet.instructions[i], b=transaction.instructions[i]
      assert.equal(a.programId.toString(),b.programId.toString())
      assert.deepEqual(a.keys.map(k=>k.pubkey.toString()),b.keys.map(k=>k.pubkey.toString()))
      assert.ok(a.data.equals(b.data))
    }
    await sendAndConfirmTransaction(connection, deeds.length%2?packet:transaction, [player], { commitment: 'confirmed' })
    assert.equal(before - await connection.getBalance(player.publicKey), cost)
    deeds.push(deed)
  }
  assert.equal(new Set(deeds.map(deed => deed.mint.toBase58())).size, Object.keys(catalog).length)
  for (const deed of deeds) {
    for (let i = 0; i < 80 && !await connection.getAccountInfo(deed.mint, 'finalized'); i++) {
      await new Promise(resolve => setTimeout(resolve, 500))
    }
    await verify(connection, deed)
    const retry = await prepare(connection, deed)
    await assert.rejects(sendAndConfirmTransaction(connection, retry.transaction, [player]), /already in use|custom program error: 0x0/)
    console.log('Verified', deed.name, deed.mint.toBase58(), deed.account.toBase58(), player.publicKey.toBase58())
  }
  const index = await ledger('http://127.0.0.1:19899').read(player.publicKey.toString())
  assert.deepEqual(index.claims.map(x=>x.mint),deeds.map(d=>d.mint.toString()))
  assert.equal((await ledger('http://127.0.0.1:19899').read(Keypair.generate().publicKey.toString())).claims.length,0)
})
