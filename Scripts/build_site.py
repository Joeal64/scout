#!/usr/bin/env python3
"""Puts the same menu and footer on every page of the website, and turns the guides in docs/*.md into pages.
Run it after changing the menu, the footer or one of those guides:  python3 Scripts/build_site.py"""
import html, json, re, shutil
from pathlib import Path

docs = Path(__file__).resolve().parent.parent / 'docs'
RELEASE = 'https://github.com/Joeal64/scout/releases/latest'
MENU = [('./', 'Home', 'index'), ('setup.html', 'Install', 'setup'), ('./#features', 'Features', ''), ('interviews/', 'Interviews', 'interviews'), ('updates.html', "What's new", 'updates'),
        ('./#faq', 'FAQ', ''), ('help.html', 'Help', 'help')]
FOOTER = [('./', 'Home', 'index'), ('setup.html', 'Install', 'setup'), ('interviews/', 'Interviews', 'interviews'), ('updates.html', "What's new", 'updates'), ('help.html', 'Help', 'help'), ('privacy.html', 'Privacy', 'privacy'), ('permissions.html', 'Permissions', 'permissions'), ('https://discord.gg/znR86vvJeS', 'Discord', ''), ('https://x.com/ScoutJobsApp', 'X', ''), ('https://www.youtube.com/@ScoutJobsApp', 'YouTube', ''), ('https://github.com/Joeal64/scout', 'GitHub', '')]
GUIDES = {'privacy': 'PRIVACY.md', 'permissions': 'PERMISSIONS.md', 'help': 'TROUBLESHOOTING.md'}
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
# One page per company with an interview guide, from the same guides.json the apps use.
def rooted(t):
    """The shared menu uses addresses that only work from the top folder."""
    return re.sub(r'(href|src)="(?!https?:|/|#)(?:\./)?', r'\1="/', t)
def slug(name): return re.sub(r'[^a-z0-9]+', '-', name.lower().replace('&', ' and ')).strip('-')
def interview_page(path, title, about, body):
    e, url = html.escape, f'{SITE}/{path}'
    return f'''<!doctype html>
<!-- Made from guides.json by Scripts/build_site.py. -->
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(title)}</title>
<meta name="description" content="{e(about)}">
<link rel="canonical" href="{url}">
<meta property="og:type" content="article">
<meta property="og:site_name" content="Scout Jobs">
<meta property="og:title" content="{e(title)}">
<meta property="og:description" content="{e(about)}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{SITE}/assets/share.png">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:site" content="@ScoutJobsApp">
<link rel="icon" href="/assets/icon.png">
<link rel="stylesheet" href="/nav.css">
<script src="/count.js" defer></script></head>
<body class="guide">
{rooted(menu('interviews'))}
<main>
{body}
</main>
{rooted(footer('interviews'))}
</body>
</html>
'''
data = json.loads((docs / 'guides.json').read_text())
guides = sorted(((n, c) for n, c in data['companies'].items() if c.get('interviews')), key=lambda x: x[0].lower())
shutil.rmtree(docs / 'interviews', ignore_errors=True); (docs / 'interviews').mkdir()
esc = lambda t: html.escape(t, quote=False)
host = lambda u: re.sub(r'^www\.', '', u.split('/')[2])
for name, c in guides:
    body = [f'<p><a href="/interviews/">All interview guides</a></p>', f'<h1>{esc(name)} interview process</h1>']
    if c.get('summary'):
        credit = f' <a href="{html.escape(c["credit"])}">Wikipedia</a>' if 'wikipedia' in c.get('credit', '') else ''
        body.append(f'<p>{esc(c["summary"])}{credit}</p>')
    several = len(c['interviews']) > 1
    for g in c['interviews']:
        h = 3 if several or g.get('role') else 2
        if h == 3: body.append(f'<h2>{esc(g.get("role") or "Other roles")}</h2>')
        origin = f'From what {esc(name)} says about its own process' if g['by'] == 'employer' else 'From what candidates have reported'
        body.append('<p>' + origin + (f' in {g["year"]}' if g.get('year') else '') + '.' + (f' It usually takes {esc(g["takes"])}.' if g.get('takes') else '') + '</p>')
        body.append(f'<h{h}>Stages</h{h}><ol>' + ''.join(f'<li><b>{esc(a)}</b>' + (f'<br>{esc(b)}' if b else '') + '</li>' for a, b in g['stages']) + '</ol>')
        if g.get('prepare'): body.append(f'<h{h}>How to prepare</h{h}><ul>' + ''.join(f'<li>{esc(t)}</li>' for t in g['prepare']) + '</ul>')
        body.append('<p>Sources: ' + ', '.join(f'<a href="{html.escape(u)}" rel="nofollow">{host(u)}</a>' for u in g['sources']) + '</p>')
    if c.get('jobs'): body.append(f'<h2>{esc(name)} jobs</h2><p><a href="{html.escape(c["jobs"])}" rel="nofollow">See open jobs on the {esc(name)} site</a>. <a href="/">Scout</a> is a free Mac and Windows app that can check it for you every morning and show you only the new jobs that fit.</p>')
    body.append(f'<p>Interviews change, so check with your recruiter. This page isn\'t made by {esc(name)}.</p>')
    first = c['interviews'][0]['stages']
    about = f'{name} interview stages in order: ' + ', '.join((lambda t: t[0].lower() + t[1:] if i else t)(re.split(r', (?:about |up to )?\d|, half a', a)[0]) for i, (a, _) in enumerate(first)) + '. Plus how to prepare, with sources.'
    path = f'interviews/{slug(name)}'
    (docs / f'{path}.html').write_text(interview_page(path, f'{name} interview process and how to prepare · Scout Jobs', about, '\n'.join(body)))
(docs / 'interviews' / 'index.html').write_text(interview_page('interviews/', 'Interview guides: stages and how to prepare · Scout Jobs', f'How {len(guides)} companies interview, stage by stage, with how to prepare and where the information comes from.',
    f'<h1>Interview guides</h1>\n<p>How {len(guides)} companies interview, stage by stage, and how to prepare. Every guide links to its sources.</p>\n<ul>' + ''.join(f'<li><a href="/interviews/{slug(n)}">{esc(n)}</a></li>' for n, _ in guides) + '</ul>\n<p>These guides are also in <a href="/">Scout</a>, a free Mac and Windows app that checks job boards every morning.</p>'))
PAGES = [p for p, _, _ in SEO.values()] + ['interviews/'] + [f'interviews/{slug(n)}' for n, _ in guides]
(docs / 'sitemap.xml').write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n' + ''.join(f'  <url><loc>{SITE}/{p}</loc></url>\n' for p in PAGES) + '</urlset>\n')
(docs / 'robots.txt').write_text(f'User-agent: *\nAllow: /\nSitemap: {SITE}/sitemap.xml\n')
(docs / '404.html').write_text(f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex"><title>Page not found · Scout Jobs</title>
<link rel="icon" href="/assets/icon.png"><link rel="stylesheet" href="/nav.css"></head>
<body class="guide">{menu('').replace('href="./', 'href="/').replace('href="setup', 'href="/setup').replace('href="updates', 'href="/updates').replace('href="help', 'href="/help').replace('href="interviews', 'href="/interviews').replace('src="assets', 'src="/assets')}
<main><h1>Page not found</h1><p><a href="/">Go to the home page</a></p></main></body></html>
''')
print('site pages updated')
