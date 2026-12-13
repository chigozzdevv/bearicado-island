import assert from 'node:assert/strict'
import { test } from 'node:test'
import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'
import { generateKeyPairSync } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'
import { PublicKey } from '@solana/web3.js'
import { identify, ISSUER } from './parcel.js'
import { layouts } from './templates.js'
import { endorse } from '../../server/src/island/issuer.ts'

const resource = name => readFileSync(new URL('../../game/' + name, import.meta.url), 'utf8')
const catalog = {
  ...JSON.parse(resource('world/territories.json')),
  ...JSON.parse(resource('world/winter_routes.json')),
}
const bundle = resource('platform/claim.js')
const template = resource('platform/claim.html')
const owner = new PublicKey(Buffer.alloc(32,1))

test('the shipped Mac bundle rejects unsigned and untrusted island approvals', async () => {
  const parcel = {id:'river',owner:owner.toString(),name:catalog.river.name,area:120}
  const deed = await identify(owner,parcel)
  for (const signature of [Buffer.alloc(64),Buffer.alloc(64,7)]) {
    parcel.plan = {owner:parcel.owner,parcel:parcel.id,account:deed.account.toBuffer().toString('base64'),
      rent:1000000,block:Buffer.alloc(32,3).toString('base64'),signature:signature.toString('base64'),lastValidBlockHeight:80}
    const elements = {'#parcel':{textContent:JSON.stringify(parcel)}, button:{}, '#wallet':{}, '#status':{}, a:{}}
    runInNewContext(bundle,{
      window:{solflare:{publicKey:owner,connect:async()=>{}}},document:{querySelector:key=>elements[key]},
      TextEncoder,TextDecoder,setTimeout,clearTimeout,URL,crypto:globalThis.crypto,
      fetch:async(_url,{body})=>{
        const request=JSON.parse(body)
        assert.equal(request.method,'getAccountInfo')
        return {ok:true,status:200,text:async()=>JSON.stringify({id:request.id,jsonrpc:'2.0',result:{context:{slot:1},value:null}})}
      }
    })
    await elements.button.onclick()
    assert.equal(elements.button.textContent,'Reconnect wallet')
    assert.match(elements['#status'].textContent,/approval|signature/i)
  }
})

test('the Mac browser quotes each co-signed parcel with both signature fees', async () => {
  assert.match(template, /id="parcel" type="application\/json">{{parcel}}/)
  assert.match(template, /src="{{path}}\/claim\.js"/)
  assert.deepEqual(await layouts(),JSON.parse(resource('world/deeds.json')))
  // Use an ephemeral issuer and in-memory bundle so no test key enters an export.
  const keys = generateKeyPairSync('ed25519')
  const issuer = new PublicKey(keys.publicKey.export({format:'der',type:'spki'}).subarray(-32)).toBase58()
  const packets = await layouts(issuer)
  const {outputFiles} = await build({
    absWorkingDir:fileURLToPath(new URL('.',import.meta.url)),
    entryPoints:['browser.js'],bundle:true,platform:'browser',write:false,inject:['./buffer.js'],
    define:{'process.env.NODE_ENV':'"production"'},
    plugins:[{name:'fixture',setup(ctx){
      ctx.onLoad({filter:/\/parcel\.js$/},args=>({contents:readFileSync(args.path,'utf8').replace(ISSUER,issuer)}))
      ctx.onLoad({filter:/\/deeds\.json$/},()=>({contents:JSON.stringify(packets),loader:'json'}))
    }}]
  })
  const seen = new Set()
  for (const [id, plot] of Object.entries(catalog)) {
    const parcel = { id, name: plot.name, area: plot.bounds[2] * plot.bounds[3], owner: owner.toBase58() }
    const expected = await identify(owner, parcel, issuer)
    const block = new PublicKey(Buffer.alloc(32,3))
    parcel.plan = {parcel:id,owner:parcel.owner,account:expected.account.toBuffer().toString('base64'),
      block:block.toBuffer().toString('base64'),lastValidBlockHeight:80,rent:1000000,
      signature:endorse(packets[id],keys.privateKey,parcel.owner,id,expected.mint.toString(),expected.account.toString(),block.toString(),1000000)}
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
        case 'getFeeForMessage':
          assert.equal(Buffer.from(request.params[0],'base64')[0],2)
          result = {context,value:10000}
          break
        case 'getBalance': result = {context, value: 100000000}; break
        default: throw new Error('Unexpected network method ' + request.method)
      }
      return {ok: true, status: 200, text: async () => JSON.stringify({id: request.id, jsonrpc: '2.0', result})}
    }
    runInNewContext(outputFiles[0].text, {
      document: {querySelector: key => elements[key]},
      window: {phantom: {solana: {publicKey: owner, connect: async () => {}}}},
      fetch, TextEncoder, TextDecoder, setTimeout, clearTimeout, URL, crypto: globalThis.crypto,
    })
    await elements.button.onclick()
    assert.equal(elements.button.textContent, 'Approve claim in wallet', id + ' — ' + elements['#status'].textContent)
    assert.match(elements['#status'].textContent, /0\.002010 Devnet SOL/)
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
