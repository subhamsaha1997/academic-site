"""Build a portable, static site with Python's standard library."""
from html import escape
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'site'
CONTENT = ROOT / 'content'


def read(path):
    return path.read_text(encoding='utf-8').strip()


def render(path, title, description, content, active=None):
    prefix = '../' if '/' in path else ''
    toggle = ('<button id="theme-toggle" type="button" hidden '
              'aria-label="Switch to light theme">☀</button>')
    pages = [('notes.html', 'Notes'), ('photos.html', 'Photos')]
    if active:
        pages.insert(0, ('index.html', 'Home'))
        navigation = read(CONTENT / 'header.html').replace('{{toggle}}', toggle)
        layout = 'standalone'
    else:
        cv = '<a href="files/cv.pdf">CV [PDF]</a>' if (ROOT / 'files/cv.pdf').is_file() else ''
        navigation = read(CONTENT / 'sidebar.html').replace('{{cv}}', cv)
        content = toggle + '\n' + content
        layout = 'page'

    links = []
    for target, label in pages:
        current = ' aria-current="page"' if active == target else ''
        links.append(f'<a href="{prefix}{target}"{current}>{label}</a>')
    html = (read(ROOT / 'index.html')
            .replace('{{navigation}}', navigation)
            .replace('{{pages}}', '\n    '.join(links))
            .replace('{{layout}}', layout)
            .replace('{{title}}', escape(title) + ' — ' if title else '')
            .replace('{{description}}', escape(description))
            .replace('{{root}}', prefix)
            .replace('{{content}}', content))
    (OUT / path).write_text(html + '\n', encoding='utf-8')


def serialize(items):
    return '\n'.join(ET.tostring(i, encoding='unicode', method='html').strip() for i in items)


def split_items(name):
    """Keep one source list and bake both groups into the output HTML."""
    data = read(CONTENT / (name + '.html'))
    if name == 'publications':
        items = list(ET.fromstring(data))
    else:
        items = list(ET.fromstring('<root>' + data + '</root>'))
    if name == 'news':
        items.sort(key=lambda item: item.attrib['data-date'], reverse=True)
        return items[:4], items[4:]
    selected, other = [], []
    for item in items:
        (selected if 'selected' in item.attrib['class'].split() else other).append(item)
    return selected, other


def group(items, name):
    tag = 'ol' if name == 'publications' else 'div'
    return f'<{tag} class="{name}">{serialize(items)}</{tag}>'


def more(items, name, label):
    if not items:
        return ''
    return (f'<details><summary>{label} ({len(items)})</summary>'
            f'{group(items, name)}</details>')


def section(anchor, heading, body):
    return f'<section id="{anchor}"><h2>{heading}</h2>{body}</section>'


def home():
    news, older = split_items('news')
    papers, others = split_items('publications')
    quotes, extra = split_items('quotes')
    return '\n'.join([
        section('about', 'About', read(CONTENT / 'about.html')),
        section('news', 'News', group(news, 'news') + more(older, 'news', 'More News')),
        section('research', 'Research', read(CONTENT / 'research.html')),
        section('publications', 'Selected Publications',
                group(papers, 'publications') + read(CONTENT / 'thesis.html')
                + more(others, 'publications', 'Other Publications')),
        section('quotes', 'My Advisors Once Said',
                '<p class="section-intro">A small collection of memorable words of wisdom, '
                'unsolicited advice, and other remarks picked up along the way.</p>'
                + group(quotes, 'quotes') + more(extra, 'quotes', 'More Wisdom')),
    ])


def notes():
    entries = []
    footer = ('<nav class="note-footer" aria-label="Article navigation">'
              '<a href="../notes.html">← All notes</a><a href="#top">Back to top ↑</a></nav>')
    for file in (ROOT / 'notes').glob('*.html'):
        source = read(file)
        article = ET.fromstring('<article>' + source + '</article>')
        title = ''.join(article.find('h1').itertext()).strip()
        intro = ' '.join(''.join(article.find('p').itertext()).split())
        date = article.find('time')
        stamp = date.attrib['datetime'] if date is not None else ''
        when = serialize([date]) if date is not None else ''
        path = 'notes/' + file.name
        entry = f'<li>{when}<a href="{escape(path)}">{escape(title)}</a></li>'
        entries.append((stamp, file.name, entry))
        render(path, title, intro, f'<article class="note">{source}</article>' + footer,
               'notes.html')
    listing = '\n'.join(entry for _, _, entry in sorted(entries, reverse=True))
    render('notes.html', 'Notes', 'Short notes on research by Subham Saha.',
           '<section id="notes"><h1>Notes</h1>'
           '<p>A few thoughts on things I find interesting.</p>'
           f'<ul class="note-list">{listing}</ul></section>', 'notes.html')


def build():
    if OUT.exists():
        shutil.rmtree(OUT)
    for folder in ['notes', 'fonts', 'images']:
        (OUT / folder).mkdir(parents=True)
    for asset in ['style.css', 'theme.js', 'favicon.svg', 'images/profile.webp',
                  'fonts/OFL.txt', 'google38e3ebfc27d4fac7.html']:
        shutil.copyfile(ROOT / asset, OUT / asset)
    for font in (ROOT / 'fonts').glob('*.woff2'):
        shutil.copyfile(font, OUT / 'fonts' / font.name)
    for folder in ['files', 'images/photos']:
        shutil.copytree(ROOT / folder, OUT / folder)
    render('index.html', '', 'Subham Saha, PhD candidate at MIT LIDS and AeroAstro. '
           'Research in nonlinear control, monitoring, and communication systems.', home())
    render('photos.html', 'Photos', 'Photographs by Subham Saha.',
           '<section id="photos"><h1>Photos</h1>' + read(CONTENT / 'photos.html')
           + '</section>', 'photos.html')
    notes()
    print('Built site/')


if __name__ == '__main__':
    build()
