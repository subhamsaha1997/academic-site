# Subham Saha’s academic site

The site uses [Hugo](https://gohugo.io/installation/) with local templates,
fonts, CSS and JavaScript. Install Hugo **v0.158.0 or newer**. The build
checks cover v0.158.0 (standard) and v0.172.3 (withdeploy).
The build uses Bash and the validator uses Python 3.

## Write a note

Run these commands from the repository root.

```sh
hugo new content notes/sampling.md
make preview
```

Open the local address Hugo prints and select Notes. Edit
`content/notes/sampling.md` and save to refresh the preview. Keep the date
that Hugo generated or change it to the publication date. For example,

```markdown
---
title: "When should a sensor sample?"
date: 2026-12-18
draft: true
---

What changes when the last packet is still in flight?

## A small example

For a fixed sampling interval $T$, the rate is

$$
r = \frac{1}{T}.
$$
```

Change `draft` to `false` to publish on the next build. Future-dated notes
appear once the site is rebuilt after their date. The index sorts by date,
newest first. The filename determines the public URL, e.g.
`notes/sampling.html`. Keep the filename stable when editing a title.

The template supplies the title, date, navigation and footer. An optional
`description` overrides the automatic page summary. Math renders to MathML
during the build. Use `$...$` or `\(...\)` inline and `$$` on separate
lines for display equations. Link to downloads with `[PDF](../files/paper.pdf)`.

For interactive figures, see `{{< roofline >}}` in the satellite note.
Its markup lives in `layouts/_shortcodes/roofline.html` and its behavior in
`assets/files/satellite-roofline.js`. The initial plot works without
JavaScript. Markdown allows raw HTML for the author's tables and details
blocks, so review contributions before publishing them.

## Build and deploy

- `make preview` starts a local Hugo server including drafts.
- `make check` rebuilds `site/` without drafts and checks the public URLs,
  links, navigation, anchors, math and assets. Use `make` or `./build.sh`
  for a production build alone.
- Hugo includes a content hash in the CSS and JavaScript filenames so
  browsers fetch the matching assets after a layout change. Deploy the
  entire build, including the new filenames. The original filenames stay
  available for older pages.
- To inspect the exact output, run `python3 -m http.server 8000 --directory site`
  and open <http://localhost:8000/>.
- **`make serve` deploys to MIT.** It runs `make check` first, then syncs
  `site/` to `subhams@athena.dialup.mit.edu:~/www/` with `rsync --delete`.
  This removes remote files absent from the production build.

## Edit the site

- Edit the biography in `content/_index.md`, the profile in
  `layouts/_partials/profile.html` and the other homepage text in
  `layouts/_partials/research.html` and `layouts/_partials/thesis.html`.
- Add dated items in `data/news.yaml`. The four newest appear first.
  Set `selected: true` for featured entries in `data/publications.yaml`
  and `data/quotes.yaml`. Put citations in `static/files/bib/`.
- Edit the notes introduction in `content/notes/_index.md`. Add photo
  filenames, captions and alt text in `content/photos.md`. Store the original
  and a matching WebP preview in `static/images/photos/`.
- Everything in `static/` is public. A file at `static/files/cv.pdf`
  enables the CV link. Edit `assets/style.css` and `assets/theme.js` for
  appearance and theme behavior. Both menus use `layouts/_partials/nav.html`.

## Updating web assets

The optimized assets are committed. These optional commands require
ImageMagick and FontTools with Brotli support.

```sh
magick images/profile.jpg -auto-orient -thumbnail '800x800>' -strip -quality 84 static/images/profile.webp
for photo in static/images/photos/*.png static/images/photos/*.jpeg; do
  magick "$photo" -auto-orient -thumbnail '1000x1000>' -strip -quality 82 "${photo%.*}.webp"
done
for weight in Regular Bold Italic; do
  pyftsubset "fonts/BlexMonoNerdFontMono-$weight.ttf" --flavor=woff2 \
    --unicodes='U+0000-024F,U+0300-036F,U+0370-03FF,U+1E00-1EFF,U+2000-206F,U+20AC,U+2100-22FF,U+2600,U+263E' \
    --name-IDs='*' --output-file="static/fonts/BlexMono-$weight.woff2"
done
```

Web font subsets are distributed under the SIL Open Font License in
`static/fonts/OFL.txt`.
