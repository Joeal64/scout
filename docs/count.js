// No cookies, storage, visitor ID, page URL or referrer.
(() => {
 if (navigator.doNotTrack === '1' || navigator.globalPrivacyControl || navigator.webdriver) return
 const count = event => fetch('/count', {method:'POST',credentials:'omit',referrerPolicy:'no-referrer',keepalive:true,headers:{'X-Scout-Event':event}}).catch(()=>{})
 const path = location.pathname.replace(/^\//,'').replace(/\.html$/,'').replace(/^index$/,'') || 'home'
 const page = path.startsWith('interviews') ? 'interviews' : path
 if (!['home','setup','updates','help','privacy','permissions','interviews'].includes(page))return
 count(page)
 document.addEventListener('click', e=>{
   const a=e.target.closest('a[href]')
   if(!a)return
   if(a.hostname==='github.com'&&/^\/Joeal64\/scout\/releases\/(latest|download)(\/|$)/.test(a.pathname))count('download')
   else if(a.hash==='#features'||a.hash==='#faq')count(a.hash.slice(1))
 })
})()
