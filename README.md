# mcglynn.dev

The source for [mcglynn.dev](https://mcglynn.dev). Pages are plain Markdown and the static site generator is a dependency-free Zig program maintained in this repository.

## Build

Install Zig 0.16.0, then run:

```sh
zig build test
zig build site
```

The generated site is written to `build/`. To build and run the Zig preview server:

```sh
zig build serve
```

Open `http://localhost:8000/`.

## Content

The generator recursively reads Markdown from `blog/` and `docs/docs/`. Each published file starts with flat front matter:

```yaml
---
title: Example page
route: /docs/example
kind: doc
summary: A short description for lists and metadata.
updated: 2026-07-09
order: 10
---
```

Posts use `kind: post` and require a `date` in `YYYY-MM-DD` form. The one home page uses `kind: home`. Set `draft: true` to parse metadata without publishing the page.

Supported Markdown includes headings, paragraphs, ordered and unordered lists, block quotes, fenced code, inline code, emphasis, strong text, links, images, tables, footnotes, horizontal rules, and `$$` math delimiters. Inline `$$...$$` and standalone `$$` blocks are rendered with the pinned, self-hosted KaTeX 0.16.11 assets under `static/vendor/katex/`. Raw HTML is escaped. Link and image URL schemes are validated during generation.

Images next to a Markdown file are copied below `/media/<page-route>/`. Files in `static/` are copied to the site root. The existing C++ FAQ mirror remains under `static/mirror/c++-faq/`.

## Layout

- `sitegen/markdown.zig`: block and inline Markdown parser
- `sitegen/site.zig`: metadata, routes, templates, feeds, and asset copying
- `static/site.css`: site presentation
- `.github/workflows/`: test and GitHub Pages deployment
