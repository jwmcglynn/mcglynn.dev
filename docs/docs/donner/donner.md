---
title: Donner SVG
route: /docs/donner
kind: doc
summary: Architecture notes for an embeddable C++20 SVG rendering library.
order: 25
draft: true
---

[Donner](https://github.com/jwmcglynn/donner) is a modern C++20 SVG rendering library. It aims to provide browser-level SVG functionality in a form that can be embedded into applications and games without embedding a browser.

Current areas of work include:

- SVG 2 shapes, fills, strokes, gradients, and document behavior.
- CSS parsing, selectors, cascading, and property inheritance.
- An EnTT-backed document tree with a DOM-style API.
- A two-phase renderer that builds and caches a rendering tree.

## System context

![System context diagram](System%20Context.svg)

At its core, Donner treats an SVG as a dynamic scene rather than a static image. An application can load a document, query or modify it through the API, and turn the resulting scene into draw commands each frame.

The rendering backend remains a separate concern. Donner currently targets Skia while the document model and renderer mature.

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
