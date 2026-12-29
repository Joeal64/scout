import {onRequest} from '../functions/count.js'
import {strict as assert} from 'node:assert'
import {readFileSync} from 'node:fs'
import vm from 'node:vm'
const site='https://usescout.pages.dev'
let written=[]
async function send(name,headers={},method='POST',body){
const request=new Request(site+'/count',{method,headers:{'X-Scout-Event':name,...headers},body})
return (await onRequest({request,env:{USAGE:{prepare:()=>({bind:x=>({run:()=>written.push(x)})})}}})).status
}
assert.equal(await send('home',{origin:site}),204)
assert.equal(await send('mac-first_save'),204)
assert.equal(await send('windows-scan_day'),204)
assert.equal(await send('download',{origin:site,dnt:'1'}),204)
assert.equal(await send('download',{origin:site,'sec-gpc':'1'}),204)
assert.equal(await send('home',{origin:'https://example.org'}),403)
assert.equal(await send('home',{origin:site},'GET'),405)
assert.equal(await send('unknown'),400)
assert.equal(await send('mac-first_scan',{},'POST','arbitrary'),400)
assert.deepEqual(written,['home','mac-first_save','windows-scan_day'])
let calls=[],click
const context={navigator:{},location:{pathname:'/'},document:{addEventListener:(k,fn)=>click=fn},fetch:async(url,options)=>{assert.equal(url,'/count');assert.equal(options.credentials,'omit');assert.equal(options.referrerPolicy,'no-referrer');calls.push(options.headers['X-Scout-Event'])}}
const js=readFileSync('docs/count.js','utf8')
vm.runInNewContext(js,context)
click({target:{closest:()=>new URL('https://github.com/Joeal64/scout/releases/latest')}})
context.navigator.globalPrivacyControl=true
vm.runInNewContext(js,context)
assert.deepEqual(calls,['home','download'])
calls=[];context.navigator={};context.location={pathname:'/interviews/monzo'}
vm.runInNewContext(js,context)
assert.deepEqual(calls,['interviews'])
assert.equal(await send('interviews',{origin:site}),204)
console.log("Website privacy and counter tests passed")
