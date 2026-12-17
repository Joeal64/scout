#!/usr/bin/env python3
"""Puts the same menu and footer on every page of the website, and turns the guides in docs/*.md into pages.
Run it after changing the menu, the footer or one of those guides:  python3 Scripts/build_site.py"""
import html, re
from pathlib import Path

docs = Path(__file__).resolve().parent.parent / 'docs'
RELEASE = 'https://github.com/Joeal64/scout/releases/latest'
MENU = [('./', 'Home', 'index'), ('setup.html', 'Install', 'setup'), ('./#features', 'Features', ''), ('updates.html', "What's new", 'updates'),
        ('./#faq', 'FAQ', ''), ('help.html', 'Help', 'help')]
FOOTER = [('./', 'Home', 'index'), ('setup.html', 'Install', 'setup'), ('updates.html', "What's new", 'updates'), ('help.html', 'Help', 'help'), ('graduate-jobs-ireland.html', 'Graduate jobs in Ireland', 'graduate-jobs-ireland'),
          ('privacy.html', 'Privacy', 'privacy'), ('permissions.html', 'Permissions', 'permissions'), ('https://discord.gg/znR86vvJeS', 'Discord', ''), ('https://x.com/ScoutJobsApp', 'X', ''), ('https://www.youtube.com/@ScoutJobsApp', 'YouTube', ''), ('https://github.com/Joeal64/scout', 'GitHub', '')]
GUIDES = {'privacy': 'PRIVACY.md', 'permissions': 'PERMISSIONS.md', 'help': 'TROUBLESHOOTING.md', 'graduate-jobs-ireland': 'IRELAND.md'}
LINKS = {'PRIVACY.md': 'privacy.html', 'PERMISSIONS.md': 'permissions.html', 'TROUBLESHOOTING.md': 'help.html'}

def links(items, page):
    return ''.join(f'<a href="{h}"{" aria-current=" + chr(34) + "page" + chr(34) if k == page else ""}>{t}</a>' for h, t, k in items)
def menu(page):
    return (f'<nav class="site"><div>\n  <a class="home" href="./"><img src="assets/icon.png" alt="">Scout Jobs</a>\n  <div class="tabs">{links(MENU, page)}</div>\n'
            f'  <a class="get" href="{RELEASE}">Download</a>\n</div></nav>')
def footer(page):
    return f'<footer class="site-foot"><div>\n  <span>Scout Jobs</span>\n  <nav aria-label="All pages">{links(FOOTER, page)}</nav>\n</div></footer>'

def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r'`([^`]+)`', r'<code>\1</code>', t)
    t = re.sub(r'\*\*([^*]+)\*\*', r'<b>\1</b>', t)
    def link(m):
        u = m[2]
        if u != './' and not u.startswith(('http', '#')): u = LINKS.get(u.split('/')[-1], 'https://github.com/Joeal64/scout/blob/main/docs/' + u)
        return f'<a href="{u}">{m[1]}</a>'
    return re.sub(r'\[([^\]]+)\]\(([^)]+)\)', link, t)

def markdown(text):
    """Only what the guides use: headings, paragraphs, lists, tables and code blocks."""
    out, lines, i = [], text.split('\n'), 0
    while i < len(lines):
        l = lines[i]
        if not l.strip(): i += 1; continue
        if l.startswith('```'):
            j = i + 1
            while j < len(lines) and not lines[j].startswith('```'): j += 1
            out.append('<pre><code>' + html.escape('\n'.join(lines[i + 1:j])) + '</code></pre>'); i = j + 1; continue
        m = re.match(r'(#{1,4}) (.*)', l)
        if m: n = len(m[1]); out.append(f'<h{n}>{inline(m[2])}</h{n}>'); i += 1; continue
        if l.startswith('|'):
            rows = []
            while i < len(lines) and lines[i].startswith('|'): rows.append([c.strip() for c in lines[i].strip().strip('|').split('|')]); i += 1
            rows = [r for r in rows if not all(re.fullmatch(r':?-+:?', c) for c in r)]
            out.append('<div class="table"><table><tr>' + ''.join(f'<th>{inline(c)}</th>' for c in rows[0]) + '</tr>' + ''.join('<tr>' + ''.join(f'<td>{inline(c)}</td>' for c in r) + '</tr>' for r in rows[1:]) + '</table></div>'); continue
        kind = 'ul' if re.match(r'[-*] ', l) else 'ol' if re.match(r'\d+\. ', l) else None
        if kind:
            items = []
            while i < len(lines) and lines[i].strip():
                m = re.match(r'(?:[-*]|\d+\.) (.*)', lines[i])
                if m: items.append(m[1])
                else: items[-1] += ' ' + lines[i].strip()
                i += 1
            out.append(f'<{kind}>' + ''.join(f'<li>{inline(x)}</li>' for x in items) + f'</{kind}>'); continue
        para = []
        while i < len(lines) and lines[i].strip() and not re.match(r'#|\||```|[-*] |\d+\. ', lines[i]): para.append(lines[i].strip()); i += 1
        if not para: para = [l]; i += 1
        out.append('<p>' + inline(' '.join(para)) + '</p>')
    return '\n'.join(out)

for name, source in GUIDES.items():
    text = (docs / source).read_text()
    title = re.search(r'^# (.*)', text, re.M)[1]
    (docs / f'{name}.html').write_text(f'''<!doctype html>
<!-- Made from {source} by Scripts/build_site.py. Edit that file instead. -->
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)} · Scout</title>
<link rel="icon" href="assets/icon.png">
<link rel="stylesheet" href="nav.css">
</head>
<body class="guide">
{menu(name)}
<main>
{markdown(text)}
</main>
{footer(name)}
</body>
</html>
''')
for name in ['index', 'setup', 'updates']:
    f = docs / f'{name}.html'; s = f.read_text()
    s = re.sub(r'<nav class="site">.*?</nav>', lambda m: menu(name), s, count=1, flags=re.S)
    s = re.sub(r'<footer.*?</footer>\n?', '', s, flags=re.S)
    s = s.replace('</body>', footer(name) + '\n</body>', 1)
    for a, b in LINKS.items(): s = s.replace('https://github.com/Joeal64/scout/blob/main/docs/' + a, b)
    f.write_text(s)
# What search engines and link previews read. One address per page, so the old GitHub copy doesn't compete with this one.
SITE = 'https://usescout.pages.dev'
SEO = {
    'index': ('', 'Scout Jobs: free Mac and Windows app that checks job boards every morning', "Scout is a free Mac and Windows app for your job search. It checks job boards and company career pages every morning and shows you only the new jobs that fit."),
    'setup': ('setup', 'Install Scout on your Mac or PC · Scout Jobs', 'How to install Scout, connect Claude Code or Codex, add the browser extension and run your first job scan, with a short video for each step.'),
    'updates': ('updates', "What's new in Scout · Scout Jobs", 'Release notes and downloads for Scout, the free job search app for Mac and Windows.'),
    'help': ('help', 'Help · Scout Jobs', "Fixes for common problems with Scout: your Mac won't open it, the daily scan didn't run, or a job board couldn't be read."),
    'graduate-jobs-ireland': ('graduate-jobs-ireland', 'Where to find graduate software jobs in Ireland (2027) · Scout Jobs', 'The best places to find graduate software, data and IT jobs in Ireland, what to check in each posting, and which job titles to search for. Written by a final-year student in Dublin.'),
    'privacy': ('privacy', 'Privacy · Scout Jobs', 'See what Scout keeps on your device, what the website counts and how to manage optional usage sharing.'),
    'permissions': ('permissions', 'Permissions · Scout Jobs', 'The Mac and browser permissions Scout asks for, and what each one is for.'),
}
APP = ('<script type="application/ld+json">{"@context":"https://schema.org","@type":"SoftwareApplication","name":"Scout","alternateName":["Scout Jobs","ScoutJobsApp"],"applicationCategory":"BusinessApplication",'
       '"operatingSystem":"macOS 14 or later, Windows 10 or later","url":"' + SITE + '/","downloadUrl":"' + RELEASE + '","image":"' + SITE + '/assets/icon.png","description":"' + SEO['index'][2] + '",'
       '"offers":{"@type":"Offer","price":"0","priceCurrency":"EUR"},"sameAs":["https://github.com/Joeal64/scout","https://discord.gg/znR86vvJeS","https://x.com/ScoutJobsApp","https://www.youtube.com/@ScoutJobsApp"]}</script>')
for name, (path, title, about) in SEO.items():
    f = docs / f'{name}.html'; s = f.read_text(); url = f'{SITE}/{path}'
    s = re.sub(r'<!-- seo -->.*?<!-- /seo -->\n', '', s, flags=re.S)
    s = re.sub(r'<title>.*?</title>\n?', '', s, count=1, flags=re.S)
    s = re.sub(r'<meta (?:name="(?:description|twitter:[^"]*)"|property="og:[^"]*")[^>]*>\n?', '', s)
    e = html.escape
    tags = [f'<title>{e(title)}</title>', f'<meta name="description" content="{e(about)}">', f'<link rel="canonical" href="{url}">', f'<meta property="og:type" content="website">', f'<meta property="og:site_name" content="Scout Jobs">',
            f'<meta property="og:title" content="{e(title)}">', f'<meta property="og:description" content="{e(about)}">', f'<meta property="og:url" content="{url}">', f'<meta property="og:image" content="{SITE}/assets/share.png">',
            '<meta name="twitter:card" content="summary_large_image">', '<meta name="twitter:site" content="@ScoutJobsApp">'] + ([APP] if name == 'index' else [])
    s = s.replace('<meta charset="utf-8">\n', '<meta charset="utf-8">\n<!-- seo -->\n' + '\n'.join(tags) + '\n<!-- /seo -->\n', 1)
    tag = '<script src="/count.js" defer></script>'
    f.write_text(s.replace(tag, '').replace('</head>',tag+'</head>',1))
(docs / 'sitemap.xml').write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n' + ''.join(f'  <url><loc>{SITE}/{p}</loc></url>\n' for p, _, _ in SEO.values()) + '</urlset>\n')
(docs / 'robots.txt').write_text(f'User-agent: *\nAllow: /\nSitemap: {SITE}/sitemap.xml\n')
(docs / '404.html').write_text(f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex"><title>Page not found · Scout Jobs</title>
<link rel="icon" href="/assets/icon.png"><link rel="stylesheet" href="/nav.css"></head>
<body class="guide">{menu('').replace('href="./', 'href="/').replace('href="setup', 'href="/setup').replace('href="updates', 'href="/updates').replace('href="help', 'href="/help').replace('src="assets', 'src="/assets')}
<main><h1>Page not found</h1><p><a href="/">Go to the home page</a></p></main></body></html>
''')
print('site pages updated')
