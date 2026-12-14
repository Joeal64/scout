const byId = id => document.getElementById(id);
const names = {first:'First name',last:'Last name',name:'Full name',email:'Email',phone:'Phone',linkedin:'LinkedIn',github:'GitHub',portfolio:'Portfolio',
  website:'Website',address:'Address',city:'City',postcode:'Postcode',country:'Country',university:'University',degree:'Degree',graduation:'Graduation date',right_to_work:'Right to work',notice:'Notice period'};
const label = key => names[key] || (key.startsWith('custom:') ? key.slice(7) : key);
const statusLine = byId('status'), fields = byId('fields'), fill = byId('fill');
let session;
function reset() { session = null; fields.replaceChildren(); fill.hidden = true; statusLine.textContent = ''; }
byId('profile').oninput = reset;
byId('preview').onclick = async () => {
  reset();
  const raw = byId('profile').value;
  let values = {};
  try {
    const data = JSON.parse(raw);
    if (data.scout !== 1) throw Error();
    for (const key of Object.keys(names)) {
      const v = data.fields[key];
      if (typeof v === 'string' && v.trim() && v.length <= 300) values[key] = v.trim();
    }
    if (!Object.keys(values).length) throw Error();
  } catch { statusLine.textContent = 'Choose Copy profile in Scout’s Application Kit, then paste it here.'; return; }
  try {
    const [tab] = await chrome.tabs.query({active:true,currentWindow:true});
    const [frame] = await chrome.scripting.executeScript({target:{tabId:tab.id},func:scoutFields,args:[{keys:Object.keys(values)}]});
    if (raw !== byId('profile').value) return;
    if (!frame.result || !frame.documentId) throw Error();
    const {keys,url,host} = frame.result;
    if (!keys.length) { statusLine.textContent = 'No matching empty fields. Open the application form first.'; return; }
    fields.replaceChildren();
    statusLine.textContent = 'Choose what to share with ' + host;
    for (const key of keys) {
      const line = document.createElement('label'), box = document.createElement('input');
      box.type = 'checkbox'; box.value = key;
      line.append(box, label(key) + ' · ' + values[key]); fields.append(line);
    }
    session = {tabId:tab.id,documentId:frame.documentId,url,values};
    fill.hidden = false;
  } catch { statusLine.textContent = 'Open a supported Greenhouse, Lever or Ashby application in this tab.'; }
};
fill.onclick = async () => {
  if (!session) return;
  const keys = [...fields.querySelectorAll('input:checked')].map(el=>el.value);
  if (!keys.length) { statusLine.textContent = 'Select at least one field.'; return; }
  const {tabId,documentId,url,values} = session;
  const selected = Object.fromEntries(keys.map(k=>[k,values[k]]));
  reset(); byId('profile').value = '';
  try {
    const [frame] = await chrome.scripting.executeScript({target:{tabId,documentIds:[documentId]},func:scoutFields,args:[{keys,url,values:selected}]});
    statusLine.textContent = 'Filled ' + frame.result.keys.length + ' of ' + keys.length + ' fields. Check your answers before submitting.';
  } catch { statusLine.textContent = 'The form changed. Check it and preview again.'; }
};
