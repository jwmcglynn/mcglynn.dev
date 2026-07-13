---
title: How these docs are built
route: /docs/about-docs
kind: doc
summary: The current Markdown and Zig publishing boundary, plus preserved lessons from the site's earlier Docusaurus implementation.
updated: 2026-07-12
order: 30
---

The current site keeps authored pages in plain Markdown and generates static HTML with a dependency-free Zig program. Page metadata is flat and explicit, raw HTML is not executable, and page-local assets are copied beside their generated routes.

The generator intentionally supports a bounded document grammar rather than a general component framework. Self-hosted KaTeX is the only page-specific enhancement currently loaded, and it appears only on pages that contain math.

The notes below preserve useful lessons from the site's former Docusaurus and React implementation. They are historical references, not descriptions of the current runtime:

- [C4 diagrams](/docs/about-docs/c4-diagrams)
- [Historical: Building SVG diagrams in Docusaurus](/docs/about-docs/docusaurus-svg)

The current generator source and build instructions live in the [mcglynn.dev repository](https://github.com/jwmcglynn/mcglynn.dev).
