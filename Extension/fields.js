// Runs in the active tab's isolated world. No profile values enter the tab during preview.
function scoutFields(request) {
  const hosts = ['boards.greenhouse.io','job-boards.greenhouse.io','job-boards.eu.greenhouse.io','jobs.lever.co','jobs.eu.lever.co','jobs.ashbyhq.com'];
  if (location.protocol !== 'https:' || !hosts.includes(location.hostname) ||
      (request.url && location.href !== request.url)) return null;
  const labels = new Map([
    ['first name','first'], ['given name','first'], ['last name','last'], ['family name','last'],
    ['full name','name'], ['name','name'], ['email','email'], ['email address','email'],
    ['phone','phone'], ['phone number','phone'], ['mobile number','phone'],
    ['linkedin','linkedin'], ['linkedin url','linkedin'], ['linkedin profile','linkedin'],
    ['linkedin profile url','linkedin'], ['github','github'], ['github url','github'],
    ['portfolio','portfolio'], ['portfolio url','portfolio'], ['website','website'], ['personal website','website'],
    ['address','address'], ['street address','address'], ['address line 1','address'], ['home address','address'],
    ['city','city'], ['town','city'], ['city / town','city'], ['postcode','postcode'], ['post code','postcode'],
    ['postal code','postcode'], ['zip','postcode'], ['zip code','postcode'], ['eircode','postcode'], ['country','country'],
    ['school','university'], ['university','university'], ['college','university'], ['school name','university'],
    ['degree','degree'], ['qualification','degree'], ['graduation date','graduation'], ['expected graduation','graduation'],
    ['expected graduation date','graduation'], ['right to work','right_to_work'], ['notice period','notice'], ['start date','notice']
  ]);
  // Custom fields from the Application Kit match a form label with the same text.
  for (const key of request.keys) if (key.startsWith('custom:')) labels.set(key.slice(7).toLowerCase().replace(/[_-]/g,' ').trim().replace(/\s+/g,' '), key);
  const found = new Map();
  for (const el of document.querySelectorAll('input')) {
    if (!['text','email','tel','url'].includes(el.type) || el.disabled || el.readOnly ||
        el.matches(':disabled') || el.closest('[hidden],[inert],[aria-hidden="true"]') ||
        !el.checkVisibility({opacityProperty:true,visibilityProperty:true}) || el.getBoundingClientRect().width < 30) continue;
    const label = el.labels?.[0]?.innerText || el.getAttribute('aria-label') || el.name || '';
    const key = labels.get(label.toLowerCase().replace(/[_-]/g,' ').replace(/[*:]/g,'').trim().replace(/\s+/g,' '));
    if (!key || !request.keys.includes(key)) continue;
    found.set(key, found.has(key) ? null : el);
  }
  const keys = [];
  for (const [key,el] of found) {
    if (!el || el.value !== '' || !el.isConnected) continue;
    if (request.values) {
      const value = request.values[key];
      if (!value || (el.maxLength >= 0 && value.length > el.maxLength)) continue;
      Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(el,value);
      el.dispatchEvent(new Event('input',{bubbles:true}));
      el.dispatchEvent(new Event('change',{bubbles:true}));
      if (el.value !== value) continue;
    }
    keys.push(key);
  }
  return {keys,url:location.href,host:location.hostname};
}
