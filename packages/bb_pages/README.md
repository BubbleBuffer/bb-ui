# bb-pages

Turns a folder of Markdown into finished static pages in the BubbleBuffer
design: a home page, projects, a blog and a wiki. The files are plain Markdown;
the look comes from the tokens of [bb_web](../bb_web/README.md).

## Use

```sh
cd packages/bb_pages
npm ci
npx bb-pages dev example    # http://localhost:4321
npx bb-pages build example --out build/example
```

| Option | Does |
| --- | --- |
| `--out <folder>` | Where `build` writes. A build removes the files of the build before it and nothing else. |
| `--config <file>` | The config; `bb-pages.config.js` in the content folder without it. |
| `--port <number>` | For `dev`, which only this computer can reach. |
| `--drafts` | Builds pages with `published: false` too. |
| `--loose` | Broken links are warnings instead of errors. |

The finished pages also work from disk, without a server.

## Files

| File | Template | Becomes |
| --- | --- | --- |
| `index.md` | `home` | `index.html`, with a card for every project |
| `projects/*.md` | `project` | `projects/*.html` |
| `blog/*.md` | `post` | `blog/*.html`, listed in `blog/index.html` |
| `wiki/**/*.md`, and all others | `wiki` | the same path with `.html` |

Front matter is optional. Without a `title`, the title is the first `#` heading,
else the file's name. `README.md` and `index.md` are the page of their folder;
`blog/index.md` gives the list of posts a title and a text. An unknown field or a
wrong value stops the build and names the file, the line and what is allowed.

Copy one of these to start. Every field is optional.

`index.md`

```md
---
title: Tools by two cats
tagline: Miso has the ideas. Nori sits on them until they are finished.
---

A few lines about the site.
```

`projects/box-finder.md`

````md
---
title: Box Finder
tagline: Knows which box is free, and how warm it still is.
stage: Beta
icon: box-finder.svg
tint: butter            # sky, lilac, mint, butter, peach or rose
order: 1
links:                  # buttons; the first one is the main one
  Try it: https://cats.example/box-finder
  Documentation: ../wiki/README.md
related: [Nap Planner]  # titles or file names of other projects
published: true
---

What it is and why it exists.

```part gallery
pictures:
  - src: hallway-light.png
    dark: hallway-dark.png
    alt: Three boxes in the hallway
caption: The hallway in the morning
```
````

`blog/the-red-dot.md`

```md
---
title: The red dot cannot be caught
description: Four weeks, two cats, no dot.
date: 2026-05-14
tags: [research, floor]
published: true
---

The text.
```

`wiki/hunting.md`

```md
---
title: Hunting
menu: Hunting             # a short name in the page list; the heading keeps the title
order: 1                # before pages without one; those are sorted by title
---

See [[Boxes]], [[Boxes|the big ones]] or [the rules](house/rules.md#the-bowl).
```

## Markdown

CommonMark, tables, task lists (`- [ ]`) and GitHub's alerts (`> [!NOTE]`, `TIP`,
`IMPORTANT`, `WARNING`, `CAUTION`). `[[Page]]` links to a page by its title, file
name or path. Links to `.md` files lead to their pages, and headings have
GitHub's anchors. Pictures and other files a page links to are copied. A link to
a page, heading or file that is not there is an error with its file and line.

Raw HTML shows as text unless the config has `html: true`. Links may lead to
`http:`, `https:`, `mailto:` and `tel:` addresses and to paths, nothing else.

### Parts

A code block named `part` is a live part, with its data as YAML or JSON:

- `gallery`: `pictures`, a list of `src`, `alt` and optionally `dark`; `caption`.
- `cards`: a list of pages, each a title, file name or path, or `page` with its
  own `title`, `text` and `tint`, or `link` with a `title` for an address elsewhere.

A site adds its own in the config.

## Config

```js
// bb-pages.config.js
export default {
  name: 'Miso & Nori',
  url: 'https://cats.example/',   // turns on blog/atom.xml and canonical links
  icon: 'icon.svg',
  fonts: [{ family: 'Atkinson Hyperlegible Next', src: 'fonts/atkinson.woff2', weight: '200 800' }],
  parts: {
    clock: ({ zone }, { escape }) => `<my-clock zone="${escape(zone)}"></my-clock>`,
  },
  scripts: ['clock.js'],
};
```

Paths are from the content folder. The families the design uses are Atkinson
Hyperlegible Next, Bricolage Grotesque and Fragment Mono; without them the pages
use the system's fonts.

| Field | Is |
| --- | --- |
| `name`, `url`, `lang`, `icon`, `fonts` | the site |
| `nav` | label to address, instead of Projects, Blog and Wiki |
| `template` | one template for every file, whatever its folder |
| `include` | globs of the files to use; `!` in front leaves out |
| `source` | address of the content folder in a repository, for links to files that are not pages |
| `html`, `drafts`, `loose` | `true` or `false`, see above |
| `parts` | name to `(data, tools) => html`; `tools` has `escape`, `link`, `image`, `find` and `page` |
| `templates` | `home`, `project`, `post`, `blog` or `wiki` to `(page) => html` |
| `styles`, `scripts` | more files for every page, for the site's own parts |

A part and a template return HTML as it is: pass every value through `escape`.
The types are in [`src/index.js`](src/index.js). A template of your own can keep
the header and the head:

```js
import { escape, layout } from 'bb-pages';

export default {
  templates: {
    post: (page) => layout(page, `<h1>${escape(page.title)}</h1>${page.content}`),
  },
};
```

## From another site builder

```js
import { renderSite } from 'bb-pages';

const files = renderSite({ pages: [{ path: 'blog/a.md', text }], files: ['blog/a.png'], config });
// [{ path: 'blog/a.html', html }, { path: 'assets/pages.css', html }, { path: 'blog/a.png', from: 'blog/a.png' }, …]
```

It reads and writes none of the site's files. `html` is the text of a page, style
sheet, script or feed; `from` is a file to copy. Wrong content throws a
`PagesError` with all `problems`.

## This repository as a wiki

`npm run docs` builds [`docs/`](../../docs/README.md) and the packages' READMEs
into `build/docs`; `npm run docs:dev` serves them.

## Commands

| Command | Does |
| --- | --- |
| `npm test` | Runs the tests. |
| `npm run tokens` | Writes `src/generated/tokens.css` from bb_web's tokens; `tokens:check` fails when it is stale. |
| `npm run example`, `npm run example:dev` | Builds or serves [`example/`](example). |
| `npm run docs`, `npm run docs:dev` | Builds or serves this repository's docs. |
