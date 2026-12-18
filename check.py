"""Validate local links, section IDs and asset paths in the built site."""
from html.parser import HTMLParser
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit


class Page(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.ids = set()
        self.links = []
        self.path = path
        self.feed(path.read_text(encoding='utf-8'))
        self.close()

    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key == 'id':
                if value in self.ids:
                    raise ValueError(f'{self.path} has duplicate id {value}')
                self.ids.add(value)
            if key in ('src', 'href'):
                self.links.append(value)


root = Path(__file__).resolve().parent / 'site'
pages = {path: Page(path) for path in root.rglob('*.html')}
if root / 'index.html' not in pages:
    raise SystemExit('Run make first.')
for path, page in pages.items():
    for link in page.links:
        url = urlsplit(link)
        if url.scheme or url.netloc:
            continue
        target = (path.parent / unquote(url.path)).resolve() if url.path else path
        if root not in target.parents or not target.is_file():
            raise ValueError(f'{path.name} links to missing file {link}')
        if url.fragment and target in pages and unquote(url.fragment) not in pages[target].ids:
            raise ValueError(f'{path.name} links to missing section {link}')
for font in re.findall(r'url\("([^"]+)"\)', (root / 'style.css').read_text(encoding='utf-8')):
    if not (root / font).is_file():
        raise ValueError(f'Missing asset {font}')
print('Local links, anchors and assets passed.')
