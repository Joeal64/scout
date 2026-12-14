const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const manifest = JSON.parse(fs.readFileSync('Extension/manifest.json'));
assert.deepEqual(manifest.permissions,['activeTab','scripting']);
class Input {
  constructor(label,value='') { this.labels=[{innerText:label}]; this.type='text'; this.value=value; this.isConnected=true; this.maxLength=-1; }
  get value(){return this.v}
  set value(v){this.v=v}
  checkVisibility(){return !this.hidden}
  closest(){return null}
  matches(){return false}
  getBoundingClientRect(){return {width:160}}
  dispatchEvent(){}
}
const inputs = [new Input('First Name *'),new Input('Email','existing'),new Input('Phone'),new Input('Password'),new Input('GitHub'),new Input('GitHub'),new Input('Last name'),new Input('Website')];
inputs[2].hidden=true; inputs[6].readOnly=true; inputs[7].type='file';
const location={protocol:'https:',hostname:'jobs.lever.co',href:'https://jobs.lever.co/demo/apply'};
const run=vm.runInNewContext(fs.readFileSync('Extension/fields.js','utf8')+'\nscoutFields',{location,document:{querySelectorAll:()=>inputs},HTMLInputElement:Input,Event});
const keys=['first','email','phone','github','last','portfolio'];
for(const host of ['jobs.lever.co','job-boards.greenhouse.io','jobs.ashbyhq.com']){
 location.hostname=host; location.href='https://'+host+'/demo';
 assert.deepEqual([...run({keys}).keys],['first']);
 assert.equal(inputs[0].value,'');
}
const values={first:'Sample',email:'overwrite',phone:'123'};
assert.equal(run({keys,values,url:'stale'}),null);
assert.deepEqual([...run({keys,values,url:location.href}).keys],['first']);
assert.equal(inputs[0].value,'Sample'); assert.equal(inputs[1].value,'existing'); assert.equal(inputs[2].value,'');
location.hostname='other.example';
assert.equal(run({keys}),null);
console.log('Synthetic form checks passed');
