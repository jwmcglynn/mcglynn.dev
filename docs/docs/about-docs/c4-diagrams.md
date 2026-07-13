---
title: C4 diagrams
route: /docs/about-docs/c4-diagrams
kind: doc
summary: Historical lessons from a compact text model for describing software architecture diagrams.
updated: 2026-07-12
order: 40
---

> **Historical status.** This page describes a Docusaurus and React experiment from an earlier version of mcglynn.dev. The current Zig site generator publishes static SVG assets and does not parse this C4 syntax.

The earlier site had basic support for [C4 model](https://c4model.com/) diagrams through custom React components. A diagram was assembled from boxes and connections, then rendered as SVG.

The component model worked, but mixed presentation code into the document. The more useful idea was a compact text format that kept the architecture description readable on its own:

```c4
Library user
- Person
- An app with the library integrated.
-> Drawing library: Uses the API to load image files and render them

Drawing library
- Software System
- Parses input files, exposes the document model, and computes a rendering tree.
-> Rendering backend: Dispatches draw calls

Rendering backend [external]
- Software System
- Takes draw commands and renders the final image.
-> Library user: Produces rendered image buffer
```

That source contains the domain facts without depending on a particular renderer. A future diagram tool can parse the blocks, assign stable identifiers, compute layout, and emit SVG while the Markdown stays portable.

## Design constraints

- Diagram source should remain understandable as plain text.
- Node names should be stable identifiers unless an explicit ID is supplied.
- Connections should refer to declared nodes and fail the build when they do not.
- Layout hints should be optional. The renderer should produce a useful default.
- Generated SVG should include accessible labels and descriptions.

The current site keeps diagrams as static images. That is less dynamic, but it also keeps the Markdown generator focused on document structure instead of growing a second layout engine inside it.
