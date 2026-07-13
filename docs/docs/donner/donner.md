---
title: Donner SVG
route: /docs/donner
kind: doc
summary: A native SVG editor and embeddable C++20 SVG 2 and CSS engine with software and WebGPU renderers.
updated: 2026-07-12
order: 25
---

[Donner](https://github.com/jwmcglynn/donner) is a native SVG editor built on an embeddable C++20 SVG 2 and CSS engine. The editor and library use the same document model, style system, render-tree preparation, and backend interface.

This overview was checked against public Donner revision [`f60783846`](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67) on July 12, 2026. Donner is under active development, so the repository remains the authority for exact feature and build status.

## The supported boundary

Applications work through `SVGDocument`, `SVGElement`, and concrete element types such as `SVGPathElement`. These public handles provide DOM-style parsing, queries, inspection, and mutation. The underlying EnTT entities and components are an implementation detail, not a supported plugin API.

The engine currently includes:

- SVG shapes, paint servers, markers, clipping, masking, filters, images, text, and a first slice of SMIL animation.
- CSS parsing, selectors, cascading, inheritance, and SVG presentation properties.
- A mutable document tree with a DOM-style C++ facade.
- Rendering through tiny-skia or Geode behind one backend-neutral interface.
- Unit, fuzz, parser, ASCII, pixel-comparison, and resvg conformance tests.

## System context

![System context diagram](System%20Context.svg)

Donner treats an SVG as a dynamic document rather than a one-shot image. An application can parse a document, query or edit it through the public facade, and render the resulting state repeatedly.

The default library and `donner-svg` CLI backend is the software `tiny-skia-cpp` port. The editor uses Geode, Donner's WebGPU renderer, by default. Library users opt into Geode so a default build does not pull in the WebGPU runtime.

## Containers

![Container diagram](Container.svg)

The main internal areas are:

- Parser suite for XML and SVG component grammars.
- ECS document model.
- Public DOM-style API.
- CSS parser, cascade, selectors, and property registry.
- Rendering tree and backend translation.
- Base string, math, and parsing utilities.
- Unit, integration, and fuzz tests.

## Deeper references

- [From SVG elements to render commands](/docs/donner/ecs-render-pipeline) follows one path from the public DOM facade through computed ECS state, an immutable render snapshot, and backend replay.
- [Geode, a Slug-inspired SVG renderer](/docs/donner/geode-slug-renderer) separates Slug's prior art from Donner's WebGPU, SVG, and editor integration.
- [How AI changed Donner's development curve](/docs/donner/ai-acceleration) pairs a reproducible public-history chart with the engineering practices behind the 2026 expansion.
- [Donner's engineering innovation registry](/docs/donner/innovation-registry) records eight public techniques with origins, prior art, status, and limitations.
- [What SVG 2 actually changed](/docs/svg2/what-changed) checks target features against the specification, browsers, and this pinned Donner revision.
- [Donner, an SVG-native editor built on its own engine](/2026/07/09/donner-svg-editor-engine) is the dated project introduction.

## Primary sources

- [Donner README at the checked revision](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/README.md)
- [System architecture](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/architecture.md)
- [Editor architecture](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/editor_architecture.md)
- [Building Donner](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/building.md)
