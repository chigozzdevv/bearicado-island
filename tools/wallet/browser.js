import { Connection, PublicKey, clusterApiUrl } from '@solana/web3.js'
import { identify, verify } from './parcel.js'
import { quoteDeed } from './wire.js'

const parcel = JSON.parse(document.querySelector('#parcel').textContent)
const connection = new Connection(clusterApiUrl('devnet'), 'confirmed')
const action = document.querySelector('button')
const status = document.querySelector('#status')
const walletLabel = document.querySelector('#wallet')
const explorer = document.querySelector('a')
let provider
let deed
let quote

async function finish() {
  await verify(connection, deed)
  explorer.href = 'https://explorer.solana.com/address/' + deed.mint.toBase58() + '?cluster=devnet'
  explorer.hidden = false
  const response = await fetch(location.pathname + '/complete', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      owner: deed.owner.toBuffer().toString('hex'), account: deed.account.toBase58(),
      mint: deed.mint.toBase58(),
    }),
  })
  if (!response.ok) throw new Error('Reopen the claim in the game to recover this deed.')
  status.textContent = 'Finalized. Return to Bearicado Island to see the claim.'
  action.hidden = true
}

async function signMessage(owner) {
  const reward = parcel.id === 'reward'
  const request = reward ? {playerId:owner, partner:parcel.partner, receipt:parcel.receipt} : {playerId:owner, parcel:''}
  const api = 'https://bearicado.termbook.xyz'
  const challenge = await fetch(api + (reward ? '/nights/rewards/request' : '/island/request'), {
    method:'POST',redirect:'error',headers:{'Content-Type':'application/json'},body:JSON.stringify(request)
  })
  if (!challenge.ok) throw new Error('Could not issue a wallet message. Try again.')
  const {challengeId, message} = await challenge.json()
  if (!message.includes(owner) || (reward ? !message.startsWith('Bearicado Island Blade Finish') ||
      !message.includes(parcel.receipt) : !message.startsWith('bearicado.termbook.xyz wants you to sign in'))) {
    throw new Error('Unexpected wallet message.')
  }
  const signed = await provider.signMessage(new TextEncoder().encode(message),'utf8')
  if (provider.publicKey?.toString()!==owner || signed.signature?.length!==64) throw new Error('Sign again with the same wallet.')
  const response = await fetch(location.pathname + '/complete', {
    method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify({playerId:owner,challengeId,signature:Buffer.from(signed.signature).toString('base64')})
  })
  if (!response.ok) throw new Error('Reopen the wallet from Bearicado.')
  status.textContent = 'Signed. Return to the island to check the result.'
  action.hidden = true
}

async function connect() {
  provider = window.phantom?.solana ?? window.solflare
  if (!provider) throw new Error('Open this page in a browser with Phantom or Solflare installed.')
  await provider.connect()
  const owner = new PublicKey(provider.publicKey.toString())
  walletLabel.textContent = owner.toBase58()
  if (parcel.owner && parcel.owner !== owner.toBase58()) throw new Error('Choose the wallet linked to this island.')
  if (parcel.id === 'link' || parcel.id === 'reward') return signMessage(owner.toString())
  deed = await identify(owner, parcel)
  if (await connection.getAccountInfo(deed.mint, 'confirmed')) {
    status.textContent = 'Checking your existing deed…'
    await finish()
    return
  }
  quote = await quoteDeed(connection, deed, parcel.id, parcel.plan)
  const estimate = (quote.cost / 1e9).toFixed(6) + ' Devnet SOL'
  if (await connection.getBalance(owner) < quote.cost) {
    throw new Error('This wallet needs ' + estimate + ' for account rent and the network fee. Use the Solana Devnet faucet.')
  }
  status.textContent = 'Account rent and fee · ' + estimate
  action.textContent = 'Approve claim in wallet'
}

async function claim() {
  if (provider.publicKey?.toString() !== deed.owner.toBase58()) throw new Error('Wallet changed. Reconnect to continue.')
  if (await connection.getBlockHeight('confirmed') >= quote.block.lastValidBlockHeight - 5) {
    throw new Error('Approval expired. Reopen the claim in the game.')
  }
  const message = quote.transaction.serializeMessage()
  const signed = await provider.signTransaction(quote.transaction)
  if (!message.equals(signed.serializeMessage()) || !signed.verifySignatures()) {
    throw new Error('The wallet returned a different or incomplete deed. Reopen the claim.')
  }
  const signature = await connection.sendRawTransaction(signed.serialize(), { preflightCommitment: 'confirmed' })
  status.textContent = 'Waiting for Solana to finalize your claim…'
  const confirmation = await connection.confirmTransaction({ ...quote.block, signature }, 'finalized')
  if (confirmation.value.err) throw new Error('Transaction failed. Reconnect to check the deed.')
  await finish()
}

action.onclick = async () => {
  action.disabled = true
  status.textContent = 'Waiting for your wallet…'
  try {
    if (quote) await claim()
    else await connect()
  } catch (error) {
    quote = undefined
    action.textContent = 'Reconnect wallet'
    status.textContent = error.code === 4001 ? 'Approval cancelled. Your game progress is saved.' :
      String(error.message || 'Unable to reach Devnet. Reconnect to retry.').slice(0, 200)
  } finally {
    action.disabled = false
  }
}
