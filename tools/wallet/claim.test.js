import assert from 'node:assert/strict'
import { test } from 'node:test'
import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'
import { PublicKey } from '@solana/web3.js'
import { identify } from './parcel.js'

const resource = name => readFileSync(new URL('../../game/' + name, import.meta.url), 'utf8')
const catalog = {
  ...JSON.parse(resource('world/territories.json')),
  ...JSON.parse(resource('world/winter_routes.json')),
}
const bundle = resource('platform/claim.js')
const template = resource('platform/claim.html')
const owner = new PublicKey('11111111111111111111111111111111')

// Run the exact browser asset shipped by the Mac export. Keep the test offline,
// including balance, fee, rent and blockhash lookups. No private key or signature.
test('the Mac browser bundle quotes each of the distinct Devnet parcels', async () => {
  assert.match(template, /id="parcel" type="application\/json">{{parcel}}/)
  assert.match(template, /src="{{path}}\/claim\.js"/)
  const seen = new Set()
  for (const [id, plot] of Object.entries(catalog)) {
    const parcel = { id, name: plot.name, area: plot.bounds[2] * plot.bounds[3], owner: plot.parent ? owner.toBase58() : '' }
    const expected = await identify(owner, parcel)
    const elements = { '#parcel': { textContent: JSON.stringify(parcel) }, button: {}, '#wallet': {}, '#status': {}, a: {} }
    const context = { slot: 17 }
    const fetch = async (url, {body}) => {
      assert.match(url, /^https:\/\/api\.devnet\.solana\.com\/?$/)
      const request = JSON.parse(body)
      let result
      switch (request.method) {
        case 'getAccountInfo':
          assert.equal(request.params[0], expected.mint.toBase58())
          seen.add(request.params[0])
          result = {context, value: null}
          break
        case 'getMinimumBalanceForRentExemption': result = 1000000; break
        case 'getLatestBlockhash':
          result = {context, value: {blockhash: owner.toBase58(), lastValidBlockHeight: 80}}
          break
        case 'getFeeForMessage': result = {context, value: 5000}; break
        case 'getBalance': result = {context, value: 100000000}; break
        default: throw new Error('Unexpected network method ' + request.method)
      }
      return {ok: true, status: 200, text: async () => JSON.stringify({id: request.id, jsonrpc: '2.0', result})}
    }
    runInNewContext(bundle, {
      document: {querySelector: key => elements[key]},
      window: {phantom: {solana: {publicKey: owner, connect: async () => {}}}},
      fetch, TextEncoder, TextDecoder, setTimeout, clearTimeout, URL, crypto: globalThis.crypto,
    })
    await elements.button.onclick()
    assert.equal(elements.button.textContent, 'Approve claim in wallet', id + ' — ' + elements['#status'].textContent)
    assert.match(elements['#status'].textContent, /0\.002005 Devnet SOL/)
  }
  assert.equal(seen.size, Object.keys(catalog).length)
})

test('Mac links or verifies a reward with a message and returns only a signed challenge', async () => {
  for (const id of ['link', 'reward']) {
    const parcel = {id, owner:owner.toString(),partner:'marinade',receipt:'2'.repeat(87)}
    const elements = { '#parcel':{textContent:JSON.stringify(parcel)}, button:{}, '#wallet':{}, '#status':{}, a:{} }
    const message = (id==='link' ? 'bearicado.termbook.xyz wants you to sign in' :
      'Bearicado Island Blade Finish\nPublic receipt: '+parcel.receipt)+'\n'+parcel.owner
    const challengeId = '2b90fc83-0c3a-429b-beaf-974ca9f8969d'
    let callbacks=0
    const fake = {publicKey:owner,connect:async()=>{},signMessage:async bytes=>{
      assert.equal(new TextDecoder().decode(bytes),message)
      return {signature:new Uint8Array(64).fill(15)}
    }}
    runInNewContext(bundle,{
      window:{solflare:fake},document:{querySelector:key=>elements[key]},
      location:{pathname:'/temporary'},TextEncoder,TextDecoder,setTimeout,clearTimeout,URL,crypto:globalThis.crypto,
      fetch:async(url,req)=>{
        const data=JSON.parse(req.body)
        if(url==='/temporary/complete'){
          assert.deepEqual(data,{playerId:parcel.owner,signature:Buffer.alloc(64,15).toString('base64'),challengeId})
          callbacks++
          return {ok:true}
        }
        assert.equal(url,'https://bearicado.termbook.xyz'+(id==='reward'?'/nights/rewards/request':'/island/request'))
        assert.equal(data.playerId,parcel.owner)
        if (id==='reward') assert.equal(data.receipt,parcel.receipt)
        else assert.equal(data.parcel,'')
        return {ok:true,json:async()=>({challengeId,message})}
      }
    })
    await elements.button.onclick()
    assert.equal(callbacks,1,elements['#status'].textContent)
    assert.equal(elements.button.hidden,true)
  }
})
