# Subham Saha’s academic site

Run `make check` to build the site and validate local files and links.
Alternatively, run `./build.sh` and then `python3 check.py`. The only build
dependency beyond Bash is Python 3.8 or newer, using its standard library.

Preview with `python3 -m http.server 8000 --directory site` and open
<http://localhost:8000/>. Edit the sources and rebuild to see changes.
Every build replaces `site/`. The existing `make serve` command deploys
via rsync to MIT and deletes remote files absent from the build. Use the
Python command above for a local preview.

## Editing the site

- `index.html` is the shared page template. Edit the homepage profile and
  section links in `content/sidebar.html`. Notes, individual articles and
  Photos use `content/header.html`. Both menus get their page links from
  `render()` in `build.py`.
- `content/about.html`, `content/research.html`, `content/thesis.html` and
  `content/photos.html` are regular HTML fragments.
- Add news items in `content/news.html` with a `data-date="YYYY-MM-DD"`.
  The four latest appear first. Older items get a disclosure only as needed.
- Mark featured papers and quotes with the `selected` class in
  `content/publications.html` and `content/quotes.html`. Keep BibTeX files
  under `files/bib/`. Put a public CV in `files/cv.pdf` to show its link.
- All files in `files/` and `images/photos/` are published. The gallery
  uses WebP previews linked to the original images. The homepage loads
  `images/profile.webp`. Regenerate previews after replacing originals.
- `style.css` contains the palette, type and layout. `theme.js` handles the
  theme preference and section highlighting. The content works without JS.

## Adding a note

Add a file such as `notes/2027-01-sampling.html`. Each file produces a
standalone page and an index entry. Start with an `h1` title, an optional
publication month and a short opening paragraph for the page description.
The index lists dated notes newest first, followed by undated notes.
Ties use reverse filename order. Use `h2` for sections.

```html
<h1>When should a sensor sample?</h1>
<time datetime="2027-01">Jan 2027</time>
<p>What changes when the last packet is still in flight?</p>
<h2>A small example</h2>
<p>...</p>
```

Use relative paths like `../files/paper.pdf` inside notes. The builder reads
notes, news, quotes and publications as XML fragments. Close tags, use
`<br />` for line breaks and write literal ampersands as `&amp;`.

## Updating web assets

The optimized assets are committed. These optional commands require
ImageMagick and FontTools with Brotli support.

```sh
magick images/profile.jpg -auto-orient -thumbnail '800x800>' -strip -quality 84 images/profile.webp
for photo in images/photos/*.png images/photos/*.jpeg; do
  magick "$photo" -auto-orient -thumbnail '1000x1000>' -strip -quality 82 "${photo%.*}.webp"
done
for weight in Regular Bold Italic; do
  pyftsubset "fonts/BlexMonoNerdFontMono-$weight.ttf" --flavor=woff2 \
    --unicodes='U+0000-024F,U+0300-036F,U+0370-03FF,U+1E00-1EFF,U+2000-206F,U+20AC,U+2100-22FF,U+2600,U+263E' \
    --name-IDs='*' --output-file="fonts/BlexMono-$weight.woff2"
done
```

Web font subsets are distributed under the SIL Open Font License in
`fonts/OFL.txt`.
