"""Validate local links, section IDs and asset paths in the built site."""
from hashlib import sha256
from html import unescape
from html.parser import HTMLParser
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit


class Page(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.ids = set()
        self.sections = []
        self.links = []
        self.headings = 0
        self.current = []
        self.tags = set()
        self.path = path
        self.feed(path.read_text(encoding='utf-8'))
        self.close()

    def handle_starttag(self, tag, attrs):
        self.tags.add(tag)
        if tag == 'h1':
            self.headings += 1
        if tag == 'a':
            link = dict(attrs)
            if link.get('aria-current') == 'page':
                self.current.append(link['href'])
        for key, value in attrs:
            if key == 'id':
                if value in self.ids:
                    raise ValueError(f'{self.path} has duplicate id {value}')
                self.ids.add(value)
                if tag == 'section':
                    self.sections.append(value)
            if key in ('src', 'href'):
                self.links.append(value)


root = Path(__file__).resolve().parent / 'site'


def versioned_asset(name):
    source = root / name
    digest = sha256(source.read_bytes()).hexdigest()
    asset = source.with_name(f'{source.stem}.{digest}{source.suffix}')
    if not asset.is_file() or asset.read_bytes() != source.read_bytes():
        raise ValueError(f'Missing or stale asset {asset.name}')
    return asset


stylesheet = versioned_asset('style.css')
theme = versioned_asset('theme.js')
plot = versioned_asset('files/satellite-roofline.js')
home = root / 'index.html'
notes = root / 'notes.html'
photos = root / 'photos.html'
pages = {path: Page(path) for path in root.rglob('*.html') if path.is_file()}
for name in ('index.html', 'notes.html', 'photos.html',
             'notes/reflection-point.html', 'notes/satellite-roofline.html',
             'notes/triangular-solve.html'):
    if root / name not in pages:
        outputs = ', '.join(str(p.relative_to(root)) for p in pages)
        raise ValueError(f'Missing public URL {name}. Generated {outputs}')
sections = pages[home].sections
jumps = [link[1:] for link in pages[home].links if link.startswith('#') and link[1:] in sections]
if not sections or jumps != sections:
    raise ValueError('Homepage links must follow the order of the sections')

roof = pages[root / 'notes/satellite-roofline.html']
if not {'meo-rate', 'roof-line', 'roof-gain'} <= roof.ids:
    raise ValueError('Missing interactive roofline')
if 'math' not in roof.tags:
    raise ValueError('Roofline equations were not rendered')

trsm = pages[root / 'notes/triangular-solve.html']
figures = {'trsm-solve', 'trsm-threads', 'trsm-banks', 'trsm-race'}
if not figures <= trsm.ids or 'math' not in trsm.tags:
    raise ValueError('Missing CUDA figures or equations')
trsm_assets = {versioned_asset('files/trsm.css'), versioned_asset('files/trsm.js')}

sources = {root / 'files/trsm' / name for name in
           ('gtrsm.cu', 'gtrsm-warp.cu', 'graph.cuh', 'benchmark.cuh', 'Makefile')}
listings = {unescape(code) for code in re.findall(
    r'<pre[^>]*><code>(.*?)</code></pre>', trsm.path.read_text(encoding='utf-8'), re.S)}
for source in sources:
    if source.read_text(encoding='utf-8') not in listings:
        raise ValueError(f'Missing or stale source listing for {source.name}')

for path, page in pages.items():
    is_page = path in (home, notes, photos) or path.parent == root / 'notes'
    if is_page and (page.headings != 1 or 'theme-toggle' not in page.ids):
        raise ValueError(f'{path.name} is missing its layout or has multiple titles')
    targets = set()
    for link in page.links:
        url = urlsplit(link)
        if url.scheme or url.netloc:
            continue
        target = (path.parent / unquote(url.path)).resolve() if url.path else path
        targets.add(target)
        if root not in target.parents or not target.is_file():
            raise ValueError(f'{path.name} links to missing file {link}')
        if url.fragment and target in pages and unquote(url.fragment) not in pages[target].ids:
            raise ValueError(f'{path.name} links to missing section {link}')
    if not is_page:
        continue
    if not {home, notes, photos} <= targets:
        raise ValueError(f'Incomplete navigation on {path.name}')
    if not {stylesheet, theme} <= targets:
        raise ValueError(f'Missing shared theme assets on {path.name}')
    if page is roof and plot not in targets:
        raise ValueError('Missing versioned roofline script')
    if page is trsm and not trsm_assets <= targets:
        raise ValueError('Missing versioned CUDA figure assets')
    if page is trsm and not sources <= targets:
        raise ValueError('Missing CUDA source download')
    current = [(path.parent / href).resolve() for href in page.current]
    expected = notes if path.parent == root / 'notes' else path
    if current != [expected]:
        raise ValueError(f'Wrong active navigation link on {path.name}')
    if path == notes and not set((root / 'notes').glob('*.html')) <= targets:
        raise ValueError('A published note is missing from the notes index')
for font in re.findall(r'url\("([^"]+)"\)', stylesheet.read_text(encoding='utf-8')):
    if not (stylesheet.parent / font).is_file():
        raise ValueError(f'Missing asset {font}')
print('Public URLs, navigation, local links, anchors, math and assets passed.')
